import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    // Gruvbox Material, same values as the other local.gruvbox widgets.
    readonly property color bg: "#282828"
    readonly property color bg1: "#32302f"
    readonly property color bg2: "#45403d"
    readonly property color fg: "#d4be98"
    readonly property color muted: "#a89984"
    readonly property color dim: "#7c6f64"
    readonly property color accent: "#7daea3"
    readonly property color warn: "#e78a4e"
    readonly property color ok: "#a9b665"
    readonly property color danger: "#ea6962"
    readonly property string monoFont: "JetBrainsMono Nerd Font"

    // Nerd Font (Material Design) glyphs.
    readonly property string iconGpu: String.fromCodePoint(0xF08AE)
    readonly property string iconSleep: String.fromCodePoint(0xF04B2)
    readonly property string iconRestart: String.fromCodePoint(0xF0709)
    readonly property string iconPower: String.fromCodePoint(0xF0425)
    readonly property string iconStop: String.fromCodePoint(0xF04DB)
    readonly property string iconApp: String.fromCodePoint(0xF0614)
    readonly property string iconPulse: String.fromCodePoint(0xF0430)

    // Backend: reads /sys and /proc only, so watching never wakes the GPU.
    readonly property string helper: decodeURIComponent(
        Qt.resolvedUrl("../code/dgpu.py").toString().replace(/^file:\/\//, ""))
    readonly property string scanCmd: "python3 -I -S " + shq(helper) + " scan"

    property string statusPath: ""
    property string gpuStatus: ""
    readonly property bool awake: gpuStatus !== "" && gpuStatus !== "suspended"
    property string gpuName: "dGPU"
    property var apps: []
    property var cpuTemp: null
    property var cpuFan: null
    property var gpuFan: null
    property double awakeSince: 0   // epoch ms; 0 = woke before the widget started
    property bool seenAsleep: false
    property double now: Date.now()
    property string busyKey: ""
    property string message: ""
    readonly property var culprits: apps.filter(a => a.likely)

    readonly property string barLabel: {
        if (!awake) return "";
        if (culprits.length === 0) return "awake";
        return culprits[0].name.toLowerCase() + (culprits.length > 1 ? " +" + (culprits.length - 1) : "");
    }

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.status: awake ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus
    preferredRepresentation: compactRepresentation
    toolTipMainText: "dGPU " + (awake ? "awake" : "asleep")
    toolTipSubText: !awake ? "nothing is keeping it on"
        : culprits.length > 0 ? "kept on by " + culprits.map(a => a.name).join(", ")
        : apps.length > 0 ? "held by " + apps.map(a => a.name).join(", ")
        : "no visible app holds it"

    function shq(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }

    function formatAge(ms) {
        const min = Math.floor(ms / 60000);
        if (min < 1) return "under a minute";
        if (min < 60) return min + " min";
        return Math.floor(min / 60) + " h " + (min % 60) + " min";
    }

    function scan(withName) {
        exec.connectSource(scanCmd + (withName ? " --name" : ""));
    }

    function setStatus(s) {
        if (s === "" || s === gpuStatus) return;
        const wasAwake = awake;
        gpuStatus = s;
        if (awake && !wasAwake) {
            awakeSince = seenAsleep ? Date.now() : 0;
            scan(false);
        } else if (!awake) {
            seenAsleep = true;
            awakeSince = 0;
            if (!expanded) apps = [];
            else scan(false);
        }
    }

    function act(app, kind) {
        busyKey = app.key;
        message = "";
        let cmd;
        if (app.action === "poller") cmd = "kill " + app.pids[0];
        else cmd = (kind === "restart" ? "restart " : "quit ") + shq(app.unit);
        // The trailing comment keeps each run a distinct data source.
        exec.connectSource("python3 -I -S " + shq(helper) + " " + cmd + " # " + app.key.length + "-" + Date.now());
    }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            exec.disconnectSource(source);
            const out = (data["stdout"] || "").trim();
            if (source.startsWith(root.scanCmd)) {
                try {
                    const d = JSON.parse(out);
                    if (!d.ok) { root.message = d.error || "scan failed"; return; }
                    if (d.name) root.gpuName = d.name;
                    root.statusPath = d.statusPath;
                    root.apps = d.apps;
                    root.cpuTemp = d.cpuTemp;
                    root.cpuFan = d.cpuFan;
                    root.gpuFan = d.gpuFan;
                    root.setStatus(d.status);
                } catch (e) {
                    root.message = "scan failed: " + (data["stderr"] || e);
                }
            } else if (source.indexOf("/power/runtime_status") >= 0) {
                root.setStatus(out);
            } else {
                // An action finished.
                const err = (data["stderr"] || "").trim();
                root.message = data["exit code"] !== 0 && err !== "" ? err : "";
                root.busyKey = "";
                root.scan(false);
                rescanSoon.restart();
            }
        }
    }

    // Cheap poll: one shell builtin read of the sysfs power state.
    Timer {
        interval: 5000
        repeat: true
        running: root.statusPath !== ""
        onTriggered: {
            root.now = Date.now();
            exec.connectSource("read -r s < " + root.shq(root.statusPath) + " && printf %s \"$s\"");
        }
    }
    // Full scan (~25 ms) only while the GPU is awake or the popup is open.
    Timer {
        interval: root.expanded ? 3000 : 20000
        repeat: true
        running: root.awake || root.expanded
        onTriggered: root.scan(false)
    }
    // Apps take a moment to exit or start after an action.
    Timer { id: rescanSoon; interval: 2500; onTriggered: root.scan(false) }

    onExpandedChanged: () => { if (root.expanded) { root.message = ""; root.scan(false); } }
    Component.onCompleted: scan(true)

    // ---- Panel: GPU glyph, plus the likely culprit's name while awake -----
    compactRepresentation: MouseArea {
        id: compact

        property bool wasExpanded: false

        Layout.minimumWidth: row.implicitWidth + 20
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Layout.fillHeight: true
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onPressed: wasExpanded = root.expanded
        onClicked: root.expanded = !wasExpanded

        RowLayout {
            id: row
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Text {
                text: root.iconGpu
                color: root.awake ? root.warn : compact.containsMouse ? root.muted : root.dim
                font.family: root.monoFont
                font.pointSize: 10
            }
            Text {
                visible: root.barLabel.length > 0
                text: root.barLabel
                color: compact.containsMouse ? root.fg : root.muted
                font.family: root.monoFont
                font.pointSize: 10
                font.weight: Font.Bold
            }
        }
    }

    // ---- Popup: state, sensors, apps holding the GPU ----------------------
    fullRepresentation: Item {
        Layout.minimumWidth: 420
        Layout.preferredWidth: 420
        Layout.maximumWidth: 420
        Layout.minimumHeight: content.implicitHeight + 36
        Layout.preferredHeight: Layout.minimumHeight
        Layout.maximumHeight: Layout.minimumHeight

        ColumnLayout {
            id: content
            anchors { fill: parent; margins: 18 }
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                Rectangle {
                    Layout.preferredWidth: 48
                    Layout.preferredHeight: 48
                    color: root.bg1
                    Text {
                        anchors.centerIn: parent
                        text: root.awake ? root.iconGpu : root.iconSleep
                        color: root.awake ? root.warn : root.ok
                        font.family: root.monoFont
                        font.pointSize: 18
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            Layout.fillWidth: true
                            text: root.gpuName
                            elide: Text.ElideRight
                            color: root.fg
                            font.family: root.monoFont
                            font.pointSize: 11
                            font.weight: Font.Bold
                        }
                        Rectangle {
                            implicitWidth: pill.implicitWidth + 12
                            implicitHeight: pill.implicitHeight + 4
                            radius: 3
                            color: root.awake ? root.warn : root.bg2
                            Text {
                                id: pill
                                anchors.centerIn: parent
                                text: root.awake ? "AWAKE" : "ASLEEP"
                                color: root.awake ? root.bg : root.ok
                                font.family: root.monoFont
                                font.pointSize: 7
                                font.weight: Font.Bold
                                font.letterSpacing: 1
                            }
                        }
                    }
                    Text {
                        text: !root.awake ? "powered off, no fan heat from it"
                            : root.awakeSince > 0 ? "awake for " + root.formatAge(root.now - root.awakeSince)
                            : "awake since before the widget started"
                        color: root.muted
                        font.family: root.monoFont
                        font.pointSize: 9
                    }
                    Text {
                        visible: root.cpuTemp !== null
                        text: "cpu " + root.cpuTemp + "°C  ·  fans "
                            + (root.cpuFan === null ? "?" : root.cpuFan) + " / "
                            + (root.gpuFan === null ? "?" : root.gpuFan) + " rpm"
                        color: root.muted
                        font.family: root.monoFont
                        font.pointSize: 9
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.bg2 }

            Text {
                visible: root.apps.length === 0
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: root.awake ? "No visible app holds it. kwin, or something with hidden fds, may be waking it."
                                 : "No apps are holding the dGPU."
                color: root.muted
                font.family: root.monoFont
                font.pointSize: 9
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.apps.length > 0
                spacing: 2
                Repeater {
                    model: root.apps
                    delegate: AppRow {
                        required property var modelData
                        app: modelData
                        theme: root
                        onAct: kind => root.act(modelData, kind)
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: root.message !== "" ? root.message
                    : root.culprits.length > 0 ? "orange = likely keeping it awake"
                    : root.apps.length > 0 ? "idle handles alone usually let it sleep"
                    : ""
                visible: text.length > 0
                color: root.message !== "" ? root.danger : root.muted
                font.family: root.monoFont
                font.pointSize: 8
            }
        }
    }
}
