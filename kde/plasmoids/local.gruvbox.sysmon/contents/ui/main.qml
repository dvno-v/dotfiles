import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.ksysguard.sensors as Sensors

PlasmoidItem {
    id: root

    // Warm Gruvbox neutrals shared by the two desktop cards.
    readonly property color card: "#282828"
    readonly property color bg1: Qt.rgba(1, 0.95, 0.88, 0.055)
    readonly property color fg: "#d4be98"
    readonly property color muted: "#a89984"
    readonly property color accent: "#b3a28b"
    readonly property string monoFont: "JetBrainsMono Nerd Font"

    readonly property int samples: 46       // 46 x 2 s, about a minute and a half
    readonly property int interval: 2000

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    Sensors.Sensor { id: cpuUsage; sensorId: "cpu/all/usage"; updateRateLimit: root.interval }
    Sensors.Sensor { id: cpuFreq; sensorId: "cpu/all/averageFrequency"; updateRateLimit: root.interval }
    Sensors.Sensor { id: memPercent; sensorId: "memory/physical/usedPercent"; updateRateLimit: root.interval }
    Sensors.Sensor { id: memUsed; sensorId: "memory/physical/used"; updateRateLimit: root.interval }
    Sensors.Sensor { id: memTotal; sensorId: "memory/physical/total" }

    function num(sensor) {
        const v = Number(sensor.value);
        return isFinite(v) ? v : 0;
    }
    function gib(bytes) { return (bytes / 1073741824).toFixed(1); }

    property var cpuHistory: new Array(samples).fill(0)
    property var memHistory: new Array(samples).fill(0)

    Timer {
        interval: root.interval
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            root.cpuHistory = root.cpuHistory.slice(1).concat([root.num(cpuUsage)]);
            root.memHistory = root.memHistory.slice(1).concat([root.num(memPercent)]);
        }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: 320
        Layout.minimumHeight: content.implicitHeight + 44
        Layout.preferredWidth: Layout.minimumWidth
        Layout.preferredHeight: Layout.minimumHeight

        GlassCard {
            anchors.fill: parent
            wallpaper: Plasmoid.containment?.wallpaperGraphicsObject as Item
            tint: root.card
        }

        ColumnLayout {
            id: content
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 22 }
            spacing: 20

            StatBlock {
                Layout.fillWidth: true
                theme: root
                label: "CPU"
                detail: root.num(cpuFreq) > 0 ? (root.num(cpuFreq) / 1000).toFixed(1) + " GHz" : ""
                percent: root.num(cpuUsage)
                history: root.cpuHistory
            }
            StatBlock {
                Layout.fillWidth: true
                theme: root
                label: "RAM"
                detail: root.num(memTotal) > 0
                    ? root.gib(root.num(memUsed)) + " / " + root.gib(root.num(memTotal)) + " GiB" : ""
                percent: root.num(memPercent)
                history: root.memHistory
            }
        }
    }
}
