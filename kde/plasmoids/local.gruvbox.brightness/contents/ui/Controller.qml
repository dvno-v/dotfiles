import QtQuick
import org.kde.plasma.workspace.dbus as DBus

// All the state, no UI. The backlight goes through PowerDevil
// (org.kde.ScreenBrightness), the same path as the stock applet and the
// brightness keys. Below the backlight's floor, a click-through black
// layer (DimOverlay) takes over.
//
// One "level" covers both: 0..100 is the backlight percent, -1..-100 means
// backlight at its floor plus that much extra dimming.
Item {
    id: ctl

    // Opacity of the layer at 100% extra dim. KWin blends in gamma-encoded
    // space (measured: 50% opacity halves pixel values), so 0.9 keeps 10% of
    // each pixel value and the steps feel even.
    property real maxDimAlpha: 0.9
    // Set while the slider is being dragged, so the layer follows the
    // pointer instead of easing behind it.
    property bool instant: false

    property int dim: 0
    property int lastDim: 50
    readonly property int level: dim > 0 ? -dim : shownBacklight
    readonly property string levelText: dim > 0 ? "dim " + dim + "%" : shownBacklight + "%"

    property real overlayAlpha: dim / 100 * maxDimAlpha
    Behavior on overlayAlpha {
        enabled: !ctl.instant
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    // D-Bus numbers arrive wrapped ({value: n}); bools and strings may not.
    function val(v) {
        return (v !== null && v !== undefined && typeof v === "object" && v.value !== undefined) ? v.value : v;
    }
    function num(v) {
        const n = Number(val(v));
        return isFinite(n) ? n : 0;
    }

    // ---- Backlight --------------------------------------------------------
    DBusMirror {
        id: sbRoot
        service: "org.kde.ScreenBrightness"
        path: "/org/kde/ScreenBrightness"
        iface: "org.kde.ScreenBrightness"
    }

    // A string first, so the list (and the objects below) only change when
    // a display really comes or goes.
    readonly property string displayKey: sbRoot.data.DisplaysDBusNames ? Array.from(sbRoot.data.DisplaysDBusNames).join(",") : ""
    readonly property var displayNames: displayKey !== "" ? displayKey.split(",") : []
    property var displays: []

    Instantiator {
        model: ctl.displayNames
        delegate: DBusMirror {
            service: "org.kde.ScreenBrightness"
            path: "/org/kde/ScreenBrightness/" + modelData
            iface: "org.kde.ScreenBrightness.Display"
        }
        onObjectAdded: (index, object) => ctl.displays = ctl.displays.concat([object])
        onObjectRemoved: (index, object) => ctl.displays = ctl.displays.filter(d => d !== object)
    }

    // The built-in panel if there is one; its value is the one shown.
    readonly property var primary: {
        const ds = displays;
        for (const d of ds) {
            if (d.data.IsInternal === true) return d;
        }
        return ds.length > 0 ? ds[0] : null;
    }
    readonly property bool available: primary !== null && num(primary.data.MaxBrightness) > 0
    readonly property string label: primary && primary.data.Label ? String(primary.data.Label) : "Screen"
    readonly property int backlight: available
        ? Math.round(num(primary.data.Brightness) * 100 / num(primary.data.MaxBrightness)) : 0

    // What we last asked for, shown until PowerDevil's reply settles, so
    // dragging and fast scrolling never read a stale value.
    property int wantBacklight: -1
    property int sentBacklight: -1
    readonly property int shownBacklight: settle.running && wantBacklight >= 0 ? wantBacklight : backlight

    function sendBacklight() {
        sentBacklight = wantBacklight;
        settle.restart();
        for (const d of displays) {
            const max = num(d.data.MaxBrightness);
            if (max <= 0) continue;
            DBus.SessionBus.asyncCall({
                service: "org.kde.ScreenBrightness",
                path: d.path,
                iface: "org.kde.ScreenBrightness.Display",
                member: "SetBrightness",
                // flags 1 = no OSD; this widget is the feedback.
                arguments: [new DBus.int32(Math.round(wantBacklight * max / 100)), new DBus.uint32(1)]
            });
        }
    }

    function setBacklight(pct) {
        wantBacklight = Math.max(0, Math.min(100, Math.round(pct)));
        if (throttle.running) return;   // the trailing send picks it up
        sendBacklight();
        throttle.start();
    }

    // At most one SetBrightness per 40 ms while dragging, plus a final one.
    Timer {
        id: throttle
        interval: 40
        onTriggered: {
            if (ctl.wantBacklight !== ctl.sentBacklight) {
                ctl.sendBacklight();
                restart();
            }
        }
    }
    // Changes inside this window are our own echoes.
    Timer { id: settle; interval: 1200 }

    // Someone else raised the backlight (brightness-up key, PowerDevil on
    // plug-in, the stock OSD): drop the extra dim so "brighter" means brighter.
    // This is also the escape hatch if the screen ever ends up too dark.
    onBacklightChanged: {
        if (settle.running || throttle.running) return;
        if (dim > 0 && backlight > 0) dim = 0;
    }

    function setLevel(v) {
        v = Math.max(-100, Math.min(100, Math.round(v)));
        if (v < 0) {
            dim = -v;
            lastDim = dim;
            if (wantBacklight !== 0 || backlight !== 0) setBacklight(0);
        } else {
            dim = 0;
            setBacklight(v);
        }
    }

    // Scroll steps: 5% on the backlight, 10% in the extra-dim zone.
    function step(dir) {
        const l = level;
        let v;
        if (l > 0 || (l === 0 && dir > 0)) {
            v = dir > 0 ? Math.floor(l / 5) * 5 + 5 : Math.ceil(l / 5) * 5 - 5;
            v = Math.max(0, Math.min(100, v));
        } else {
            v = dir > 0 ? Math.floor(l / 10) * 10 + 10 : Math.ceil(l / 10) * 10 - 10;
            v = Math.max(-100, Math.min(0, v));
        }
        setLevel(v);
    }

    // Middle-click: jump between the backlight floor and the last extra dim.
    function toggleDim() {
        setLevel(dim > 0 ? 0 : -lastDim);
    }

    Instantiator {
        active: ctl.overlayAlpha > 0.003
        model: Qt.application.screens
        delegate: DimOverlay {
            targetScreen: modelData
            alpha: ctl.overlayAlpha
        }
    }

    // ---- Night Light ------------------------------------------------------
    DBusMirror {
        id: nl
        service: "org.kde.KWin"
        path: "/org/kde/KWin/NightLight"
        iface: "org.kde.KWin.NightLight"
    }

    readonly property bool nlAvailable: nl.data.available === true
    readonly property bool nlEnabled: nl.data.enabled === true
    readonly property bool nlInhibited: nl.data.inhibited === true
    readonly property bool nlRunning: nl.data.running === true
    readonly property bool nlDaylight: nl.data.daylight === true
    readonly property int nlTemp: num(nl.data.currentTemperature)
    readonly property int nlMode: num(nl.data.mode)
    readonly property double nlNext: num(nl.data.scheduledTransitionDateTime)
    // KWin ties an inhibition to the caller's D-Bus connection (plasmashell),
    // so it lasts until we lift it or Plasma restarts, like the stock toggle.
    property var nlCookie: null
    property bool nlBusy: false
    readonly property bool nlActive: nlEnabled && nlRunning && !nlInhibited && !(nlDaylight && nlMode !== 3)

    readonly property string nlStatus: {
        if (!nlAvailable) return "not supported here";
        if (!nlEnabled) return "off in System Settings";
        if (nlInhibited) return nlCookie !== null ? "paused" : "paused by another app";
        const at = nlNext > 0 ? Qt.formatTime(new Date(nlNext * 1000), "HH:mm") : "";
        if (nlMode === 3) return "on · " + nlTemp + " K";
        if (!nlDaylight) return "on · " + nlTemp + " K" + (at ? " · until " + at : "");
        return "daytime" + (at ? " · starts " + at : "");
    }

    function toggleNightLight() {
        if (nlBusy) return;
        nlBusy = true;
        const msg = { service: "org.kde.KWin", path: "/org/kde/KWin/NightLight", iface: "org.kde.KWin.NightLight" };
        if (nlCookie !== null) {
            msg.member = "uninhibit";
            msg.arguments = [new DBus.uint32(nlCookie)];
            DBus.SessionBus.asyncCall(msg, () => { ctl.nlCookie = null; ctl.nlBusy = false; },
                                           () => { ctl.nlCookie = null; ctl.nlBusy = false; });
        } else {
            msg.member = "inhibit";
            DBus.SessionBus.asyncCall(msg, reply => { ctl.nlCookie = ctl.num(reply.value); ctl.nlBusy = false; },
                                           () => { ctl.nlBusy = false; });
        }
    }

    // ---- Keyboard backlight (methods only, so it is polled) ---------------
    property int kbdMax: 0
    property int kbd: 0
    readonly property var kbdMsg: ({
        service: "org.kde.Solid.PowerManagement",
        path: "/org/kde/Solid/PowerManagement/Actions/KeyboardBrightnessControl",
        iface: "org.kde.Solid.PowerManagement.Actions.KeyboardBrightnessControl"
    })

    function kbdCall(member, args, done) {
        const m = Object.assign({ member: member }, kbdMsg);
        if (args) m.arguments = args;
        DBus.SessionBus.asyncCall(m, reply => { if (done) done(ctl.num(reply.value)); }, () => {});
    }
    function refreshKeyboard() {
        kbdCall("keyboardBrightnessMax", null, v => ctl.kbdMax = v);
        kbdCall("keyboardBrightness", null, v => ctl.kbd = v);
    }
    function setKeyboard(v) {
        kbd = v;
        kbdCall("setKeyboardBrightnessSilent", [new DBus.int32(v)], null);
    }

    Component.onCompleted: refreshKeyboard()
    Component.onDestruction: {
        // Don't leave Night Light paused by a widget that no longer exists.
        if (nlCookie !== null) {
            DBus.SessionBus.asyncCall({ service: "org.kde.KWin", path: "/org/kde/KWin/NightLight",
                iface: "org.kde.KWin.NightLight", member: "uninhibit", arguments: [new DBus.uint32(nlCookie)] });
        }
    }
}
