import QtQuick

// Flat Nerd Font icon button, same as the now-playing popup's, plus an
// "armed" state for actions that need a second click to confirm.
MouseArea {
    id: btn

    required property var theme
    property string glyph
    property bool armed: false
    property real glyphSize: 12
    property int box: 30

    implicitWidth: box
    implicitHeight: box
    hoverEnabled: true
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    opacity: enabled ? 1 : 0.35

    Rectangle {
        anchors.fill: parent
        radius: 3
        visible: btn.armed || (btn.containsMouse && btn.enabled)
        color: btn.armed ? btn.theme.danger : btn.theme.bg2
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    Text {
        anchors.centerIn: parent
        text: btn.glyph
        font.family: btn.theme.monoFont
        font.pointSize: btn.glyphSize
        color: btn.armed ? btn.theme.bg
             : btn.containsMouse ? btn.theme.fg : btn.theme.muted
    }
}
