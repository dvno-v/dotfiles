#!/usr/bin/env python3
"""Backend for the local.gruvbox.dgpu panel widget.

  dgpu.py scan            JSON: dGPU power state, temps/fans, apps holding it
  dgpu.py quit UNIT       stop an app's systemd unit (the whole app)
  dgpu.py restart UNIT    stop it, then launch it again from its .desktop file
  dgpu.py kill PID        end a GPU poller (nvidia-smi, btop, nvtop)

Only reads /sys and /proc. It never opens /dev/nvidia* or runs nvidia-smi,
because either would wake the dGPU it is watching.
"""
import json
import os
import re
import sys

POLLERS = {"nvidia-smi", "btop", "nvtop"}
# Always hold the dGPU open and never keep it awake on their own.
IGNORED = {"Xwayland", "kwin_wayland"}
APP_UNIT = re.compile(r"^app-.+\.(scope|service)$")


def read(path, default=""):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return default


def find_dgpu():
    base = "/sys/bus/pci/devices"
    for bdf in sorted(os.listdir(base)):
        d = os.path.join(base, bdf)
        if read(d + "/vendor") == "0x10de" and read(d + "/class").startswith("0x03"):
            return d
    return None


def gpu_name(dev):
    # Static lookup; reading the PCI config space could wake the card.
    want = read(dev + "/device").replace("0x", "")
    try:
        with open("/usr/share/hwdata/pci.ids", encoding="utf-8", errors="replace") as f:
            in_vendor = False
            for line in f:
                if line.startswith("10de "):
                    in_vendor = True
                elif in_vendor and line[:1] not in ("\t", "#", "\n"):
                    break
                elif in_vendor and line.startswith("\t") and not line.startswith("\t\t"):
                    did, _, name = line.strip().partition("  ")
                    if did == want:
                        m = re.search(r"\[(.*)\]", name)
                        name = m.group(1) if m else name
                        return re.sub(r"^GeForce ", "", name)
    except OSError:
        pass
    return "NVIDIA dGPU"


def sensors():
    out = {"cpuTemp": None, "cpuFan": None, "gpuFan": None}
    base = "/sys/class/hwmon"
    for h in os.listdir(base):
        d = os.path.join(base, h)
        name = read(d + "/name")
        for f in os.listdir(d):
            if name == "coretemp" and f.endswith("_label") and f.startswith("temp"):
                if read(os.path.join(d, f)) == "Package id 0":
                    v = read(os.path.join(d, f.replace("_label", "_input")))
                    if v:
                        out["cpuTemp"] = round(int(v) / 1000)
            elif f.startswith("fan") and f.endswith("_label"):
                label = read(os.path.join(d, f))
                key = {"cpu_fan": "cpuFan", "gpu_fan": "gpuFan"}.get(label)
                if key and out[key] is None:
                    v = read(os.path.join(d, f.replace("_label", "_input")))
                    if v.isdigit():
                        out[key] = int(v)
    return out


def unit_of(pid):
    cg = read(f"/proc/{pid}/cgroup")
    path = cg.rpartition("::")[2] if "::" in cg else ""
    return path.rsplit("/", 1)[-1], path


def unescape(s):
    return re.sub(r"\\x([0-9a-fA-F]{2})", lambda m: chr(int(m.group(1), 16)), s)


def app_dirs():
    home = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
    dirs = [home] + (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    seen, out = set(), []
    for d in dirs:
        p = os.path.join(d, "applications")
        if p not in seen and os.path.isdir(p):
            seen.add(p)
            out.append(p)
    return out


def parse_desktop(path):
    entry, section = {}, None
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            for line in f:
                line = line.strip()
                if line.startswith("["):
                    section = line
                elif section == "[Desktop Entry]" and "=" in line:
                    k, _, v = line.partition("=")
                    entry.setdefault(k.strip(), v.strip())
    except OSError:
        return None
    return entry


CACHE = os.path.join(os.environ.get("XDG_RUNTIME_DIR") or "/tmp", "dgpu-widget-cache.json")


def app_info(unit, cache):
    """(desktop id, name, icon) for an app unit, cached for the session."""
    if unit not in cache:
        did, entry = desktop_for_unit(unit)
        entry = entry or {}
        cache[unit] = [did or "", entry.get("Name", ""), entry.get("Icon", "")]
    return cache[unit]


def desktop_for_unit(unit):
    """Map app-<id>-<rand>.scope / app-<id>@<rand>.service to (desktop id, entry)."""
    if not APP_UNIT.match(unit):
        return None, None
    core = unit[4:]
    if core.endswith(".service"):
        core = core[: -len(".service")].split("@", 1)[0]
    else:
        core = core[: -len(".scope")].rsplit("-", 1)[0]
    app_id = unescape(core)
    dirs = app_dirs()

    if app_id.startswith("/"):
        # Launched by path (session restore); match a desktop file by its Exec.
        best = None
        for d in dirs:
            for f in sorted(os.listdir(d)):
                if not f.endswith(".desktop"):
                    continue
                e = parse_desktop(os.path.join(d, f))
                if not e or "Exec" not in e:
                    continue
                exe = e["Exec"].split()[0].strip('"')
                if exe == app_id:
                    return f[:-8], e
                if best is None and os.path.dirname(exe) == os.path.dirname(app_id):
                    best = (f[:-8], e)
        return best if best else (None, None)

    candidates = [app_id]
    if "-" in app_id:  # app-<launcher>-<id>-<rand>.scope (GNOME style)
        candidates.append(app_id.split("-", 1)[1])
    for cand in candidates:
        for d in dirs:
            p = os.path.join(d, cand + ".desktop")
            if os.path.isfile(p):
                return cand, parse_desktop(p)
    return None, None


def scan(dev):
    card = render = None
    for n in os.listdir(dev + "/drm"):
        if n.startswith("card"):
            card = "/dev/dri/" + n
        elif n.startswith("renderD"):
            render = "/dev/dri/" + n

    procs = {}
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            fds = os.listdir(f"/proc/{pid}/fd")
        except OSError:
            comm = read(f"/proc/{pid}/comm")
            if comm in ("btop", "nvtop"):  # fds hidden by file caps (btop has cap_perfmon)
                procs[pid] = {"comm": comm, "kinds": {"poll"}, "hidden": True}
            continue
        kinds = set()
        for fd in fds:
            try:
                t = os.readlink(f"/proc/{pid}/fd/{fd}")
            except OSError:
                continue
            if t == "/dev/nvidia-uvm":
                kinds.add("cuda")
            elif t == "/dev/nvidia-modeset":
                kinds.add("3d")
            elif t in (card, render):
                kinds.add("render")
            elif t.startswith("/dev/nvidia-caps/"):
                kinds.add("nvml")
            elif t.startswith("/dev/nvidia"):
                kinds.add("handle")
        if not kinds:
            continue
        comm = read(f"/proc/{pid}/comm")
        if comm == "nvidia-smi":
            kinds.add("poll")
        if comm not in IGNORED:
            procs[pid] = {"comm": comm, "kinds": kinds, "hidden": False}

    try:
        with open(CACHE) as f:
            cache = json.load(f)
    except (OSError, ValueError):
        cache = {}
    cache_size = len(cache)

    apps = {}
    for pid, p in procs.items():
        unit, _ = unit_of(pid)
        comm, kinds = p["comm"], p["kinds"]
        if "poll" in kinds:
            ppid = read(f"/proc/{pid}/stat").rpartition(")")[2].split()[1:2]
            parent = read(f"/proc/{ppid[0]}/comm") if ppid else ""
            key = "pid:" + pid
            name = comm
            note = "polls the GPU every 2 s"
            if parent == "ksystemstats":
                note = "left behind by System Monitor · polls every 2 s"
            elif p["hidden"]:
                note = "may poll the GPU (shown_gpus)"
            apps[key] = {"key": key, "name": name, "icon": "", "unit": unit, "desktop": "",
                         "action": "poller", "pids": [int(pid)], "kinds": set(kinds),
                         "procs": [comm], "note": note}
            continue
        if APP_UNIT.match(unit):
            key = unit
            if key not in apps:
                did, name, icon = app_info(unit, cache)
                apps[key] = {"key": key, "name": name or comm, "icon": icon, "unit": unit,
                             "desktop": did, "action": "app", "pids": [],
                             "kinds": set(), "procs": [], "note": ""}
        else:
            key = "pid:" + pid
            apps[key] = {"key": key, "name": comm, "icon": "", "unit": unit, "desktop": "",
                         "action": "none", "pids": [], "kinds": set(), "procs": [], "note": ""}
        a = apps[key]
        a["pids"].append(int(pid))
        a["kinds"] |= kinds
        if comm not in a["procs"]:
            a["procs"].append(comm)

    if len(cache) != cache_size:
        try:
            with open(CACHE, "w") as f:
                json.dump(cache, f)
        except OSError:
            pass

    labels = [("cuda", "CUDA context"), ("poll", "GPU poller"), ("3d", "3D/Vulkan"),
              ("render", "render node"), ("nvml", "NVML"), ("handle", "driver handle")]
    out = []
    for a in apps.values():
        k = a["kinds"]
        a["likely"] = bool(k & {"cuda", "poll"})
        a["what"] = " · ".join(text for key, text in labels if key in k
                                and not (key == "handle" and len(k - {"handle"}) > 0))
        a["pids"].sort()
        a["kinds"] = sorted(k)
        out.append(a)
    out.sort(key=lambda a: (not a["likely"], a["action"] == "none", a["name"].lower()))
    return out


def stop_unit(unit):
    import subprocess
    if not APP_UNIT.match(unit):
        sys.exit("refusing: not an app unit: " + unit)
    subprocess.run(["systemctl", "--user", "stop", unit], check=False, timeout=60)


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "scan"
    dev = find_dgpu()
    if cmd == "scan":
        if dev is None:
            print(json.dumps({"ok": False, "error": "no NVIDIA GPU found"}))
            return
        status = read(dev + "/power/runtime_status")
        data = {"ok": True, "status": status, "statusPath": dev + "/power/runtime_status",
                "activeMs": int(read(dev + "/power/runtime_active_time", "0") or 0),
                "apps": scan(dev)}
        data.update(sensors())
        if "--name" in sys.argv:
            data["name"] = gpu_name(dev)
        print(json.dumps(data))
    elif cmd == "quit" and len(sys.argv) == 3:
        stop_unit(sys.argv[2])
    elif cmd == "restart" and len(sys.argv) == 3:
        unit = sys.argv[2]
        did, _ = desktop_for_unit(unit)
        # Fallback: the oldest process in the unit, by its own command line.
        argv = None if did else unit_of_first(unit)[1]
        stop_unit(unit)
        import subprocess, time
        time.sleep(0.5)
        if did:
            subprocess.Popen(["kstart", "--application", did], start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        elif argv:
            subprocess.Popen(["kstart", "--"] + argv, start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    elif cmd == "kill" and len(sys.argv) == 3 and sys.argv[2].isdigit():
        pid = int(sys.argv[2])
        if read(f"/proc/{pid}/comm") not in POLLERS:
            sys.exit("refusing: not a GPU poller")
        import signal
        os.kill(pid, signal.SIGTERM)
    else:
        sys.exit(__doc__)


def unit_of_first(unit):
    """Command line of the unit's oldest process, for apps with no .desktop file."""
    oldest = None
    for pid in os.listdir("/proc"):
        if pid.isdigit() and unit_of(pid)[0] == unit:
            start = read(f"/proc/{pid}/stat").rpartition(")")[2].split()
            if len(start) > 19:
                t = int(start[19])
                if oldest is None or t < oldest[0]:
                    oldest = (t, pid)
    if oldest is None:
        return None, None
    argv = [a for a in read(f"/proc/{oldest[1]}/cmdline").split("\0") if a]
    # Electron/Chromium rewrite argv into one space-joined string.
    if len(argv) == 1 and " " in argv[0] and not os.path.exists(argv[0]):
        argv = argv[0].split()
    return oldest[1], argv or None


if __name__ == "__main__":
    main()
