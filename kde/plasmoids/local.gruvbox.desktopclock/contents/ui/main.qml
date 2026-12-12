import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    // Warm Gruvbox neutrals shared by the two desktop cards.
    readonly property color card: "#282828"
    readonly property color fg: "#d4be98"
    readonly property color muted: "#a89984"
    readonly property color accent: "#b3a28b"
    readonly property string monoFont: "JetBrainsMono Nerd Font"

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    property date now: new Date()
    readonly property var loc: Qt.locale()

    // Week in locale order (Monday first here); 0 = Sunday, as in Date.getDay().
    readonly property var weekDays: {
        const days = [];
        for (let i = 0; i < 7; i++) days.push((loc.firstDayOfWeek + i) % 7);
        return days;
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    fullRepresentation: Item {
        Layout.minimumWidth: 320
        Layout.minimumHeight: content.implicitHeight + 48
        Layout.preferredWidth: Layout.minimumWidth
        Layout.preferredHeight: Layout.minimumHeight

        GlassCard {
            anchors.fill: parent
            wallpaper: Plasmoid.containment?.wallpaperGraphicsObject as Item
            tint: root.card
        }

        ColumnLayout {
            id: content
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 24 }
            spacing: 0

            Row {
                Text {
                    text: Qt.formatTime(root.now, "HH")
                    color: root.fg
                    font.family: root.monoFont
                    font.pointSize: 54
                    font.weight: Font.ExtraBold
                }
                Text {
                    text: ":"
                    color: root.accent
                    font.family: root.monoFont
                    font.pointSize: 54
                    font.weight: Font.ExtraBold
                }
                Text {
                    text: Qt.formatTime(root.now, "mm")
                    color: root.fg
                    font.family: root.monoFont
                    font.pointSize: 54
                    font.weight: Font.ExtraBold
                }
            }

            // Short accent bar, the same mark as the workspace underline.
            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 3
                Layout.topMargin: 2
                Layout.leftMargin: 4
                color: root.accent
            }

            Text {
                Layout.topMargin: 16
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.loc.dayName(root.now.getDay(), Locale.LongFormat).toLowerCase()
                      + "  ·  " + root.now.toLocaleDateString(root.loc, "d MMMM").toLowerCase()
                color: root.muted
                font.family: root.monoFont
                font.pointSize: 11
                font.weight: Font.Bold
            }

            Row {
                Layout.topMargin: 14
                Layout.leftMargin: -6
                spacing: 0

                Repeater {
                    model: root.weekDays
                    delegate: Item {
                        id: day
                        required property int modelData
                        readonly property bool today: modelData === root.now.getDay()
                        width: 38
                        height: 26

                        Text {
                            anchors.centerIn: parent
                            text: root.loc.dayName(day.modelData, Locale.ShortFormat).toLowerCase()
                            color: day.today ? root.fg : root.muted
                            font.family: root.monoFont
                            font.pointSize: 9
                            font.weight: day.today ? Font.Bold : Font.Medium
                        }
                        Rectangle {
                            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                            width: 24
                            height: 3
                            visible: day.today
                            color: root.accent
                        }
                    }
                }
            }
        }
    }
}
