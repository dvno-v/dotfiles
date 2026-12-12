import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// One app (or poller) holding the dGPU: icon, name, what it holds, actions.
Item {
    id: row

    required property var app
    required property var theme
    signal act(string kind)

    // "" | "restart" | "quit": first click arms, second click within 3 s runs it.
    property string armed: ""
    readonly property bool busy: theme.busyKey === app.key
    readonly property string hovered: restartBtn.containsMouse ? "restart"
                                    : quitBtn.containsMouse ? "quit" : ""

    function verb(kind) {
        if (kind === "restart") return "restart " + app.name;
        return app.action === "poller" ? "stop " + app.name : "quit " + app.name;
    }
    function press(kind) {
        if (armed === kind) {
            armed = "";
            disarm.stop();
            row.act(kind);
        } else {
            armed = kind;
            disarm.restart();
        }
    }

    implicitHeight: 48
    Layout.fillWidth: true

    Timer { id: disarm; interval: 3000; onTriggered: row.armed = "" }

    Rectangle {
        anchors.fill: parent
        color: hover.containsMouse || row.armed !== "" ? row.theme.bg1 : "transparent"
    }
    // Same 2px marker language as the bar underlines: orange = likely culprit.
    Rectangle {
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        width: 2
        visible: row.app.likely
        color: row.theme.warn
    }
    MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

    RowLayout {
        anchors { fill: parent; leftMargin: 12; rightMargin: 6 }
        spacing: 12

        Item {
            Layout.preferredWidth: 24
            Layout.preferredHeight: 24
            Kirigami.Icon {
                id: appIcon
                anchors.fill: parent
                source: row.app.icon
                visible: row.app.icon !== "" && valid
            }
            Text {
                anchors.centerIn: parent
                visible: !appIcon.visible
                text: row.app.action === "poller" ? row.theme.iconPulse : row.theme.iconApp
                color: row.app.likely ? row.theme.warn : row.theme.dim
                font.family: row.theme.monoFont
                font.pointSize: 13
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: row.app.name
                elide: Text.ElideRight
                color: row.theme.fg
                font.family: row.theme.monoFont
                font.pointSize: 10
                font.weight: Font.Bold
            }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.family: row.theme.monoFont
                font.pointSize: 8
                text: row.busy ? "working…"
                    : row.armed !== "" ? "click again to " + row.verb(row.armed)
                    : row.hovered !== "" ? row.verb(row.hovered)
                    : [row.app.note || row.app.what,
                       (row.app.pids.length > 1 ? "pids " : "pid ") + row.app.pids.join(", ")]
                      .filter(s => s.length > 0).join("  ·  ")
                color: row.armed !== "" ? row.theme.danger
                     : row.busy || row.hovered !== "" ? row.theme.fg
                     : row.app.likely ? row.theme.warn : row.theme.muted
            }
        }

        GlyphButton {
            id: restartBtn
            theme: row.theme
            glyph: row.theme.iconRestart
            visible: row.app.action === "app"
            enabled: !row.busy
            armed: row.armed === "restart"
            onClicked: row.press("restart")
        }
        GlyphButton {
            id: quitBtn
            theme: row.theme
            glyph: row.app.action === "poller" ? row.theme.iconStop : row.theme.iconPower
            visible: row.app.action === "app" || row.app.action === "poller"
            enabled: !row.busy
            armed: row.armed === "quit"
            onClicked: row.press("quit")
        }
    }
}
