import QtQuick

// Flat Nerd Font icon button used by the popup player.
MouseArea {
    id: btn

    required property var theme
    property string glyph
    property bool checked: false
    property bool filled: false
    property real glyphSize: 13
    property int box: 34

    implicitWidth: box
    implicitHeight: box
    hoverEnabled: true
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    opacity: enabled ? 1 : 0.35

    Rectangle {
        anchors.fill: parent
        radius: 3
        visible: btn.filled || (btn.containsMouse && btn.enabled)
        color: btn.filled ? (btn.containsMouse ? btn.theme.accentHover : btn.theme.accent) : btn.theme.bg1
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    Text {
        anchors.centerIn: parent
        text: btn.glyph
        font.family: btn.theme.monoFont
        font.pointSize: btn.glyphSize
        color: btn.filled ? btn.theme.bg
             : btn.checked ? btn.theme.accent
             : btn.containsMouse ? btn.theme.fg : btn.theme.muted
    }
}
