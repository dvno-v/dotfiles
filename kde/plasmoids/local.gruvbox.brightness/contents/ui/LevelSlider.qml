import QtQuick

// One track for both ranges. Left of the notch is the extra-dim zone
// (backlight at its floor, black layer fading in), right of it the backlight
// 0..100%. The fill is "how much light", so it shrinks into the dim zone.
Item {
    id: s

    required property var theme
    property int level: 0            // -100..100, see Controller
    property real dimShare: 0.3      // share of the track for the dim zone
    readonly property bool dragging: area.pressed

    signal moved(int level)
    signal stepped(int dir)

    implicitHeight: 40

    readonly property real knob: 16
    readonly property real x0: knob / 2
    readonly property real x1: width - knob / 2
    readonly property real notchX: x0 + (x1 - x0) * dimShare
    readonly property real trackY: 10
    readonly property real handleX: xFor(level)
    readonly property bool inDim: level < 0

    function xFor(l) {
        return l < 0 ? notchX - (-l / 100) * (notchX - x0)
                     : notchX + (l / 100) * (x1 - notchX);
    }
    function levelAt(x) {
        x = Math.max(x0, Math.min(x1, x));
        if (Math.abs(x - notchX) < 4) return 0;   // small magnet at the floor
        if (x < notchX) return -Math.round((notchX - x) / (notchX - x0) * 100);
        return Math.round((x - notchX) / (x1 - notchX) * 100);
    }

    // Track: dim zone darker than the backlight zone.
    Rectangle {
        x: s.x0; y: s.trackY - 3
        width: s.notchX - s.x0; height: 6
        radius: 3
        color: s.theme.bg0
    }
    Rectangle {
        x: s.notchX; y: s.trackY - 3
        width: s.x1 - s.notchX; height: 6
        radius: 3
        color: s.theme.bg2
    }
    // Fill = light: the dim-zone part (orange while dimming), then the backlight part.
    Rectangle {
        x: s.x0; y: s.trackY - 3
        width: Math.max(0, Math.min(s.handleX, s.notchX) - s.x0); height: 6
        radius: 3
        color: s.inDim ? s.theme.warn : s.theme.yellow
        opacity: s.inDim ? 0.55 : 0.4
    }
    Rectangle {
        visible: s.handleX > s.notchX
        x: s.notchX; y: s.trackY - 3
        width: s.handleX - s.notchX; height: 6
        radius: 3
        color: s.theme.yellow
    }
    // The backlight floor: where KDE's own slider stops.
    Rectangle {
        x: s.notchX - 1; y: s.trackY - 8
        width: 2; height: 16
        color: s.theme.muted
    }
    // Handle.
    Rectangle {
        x: s.handleX - width / 2
        y: s.trackY - height / 2
        width: area.containsMouse || area.pressed ? s.knob : s.knob - 2
        height: width
        radius: width / 2
        color: s.inDim ? s.theme.warn : s.theme.fg
        border.width: 2
        border.color: s.theme.bg
        Behavior on width { NumberAnimation { duration: 90 } }
    }

    Text {
        y: s.trackY + 12
        x: (s.x0 + s.notchX) / 2 - width / 2
        text: "extra dim"
        color: s.inDim ? s.theme.warn : s.theme.dim
        font.family: s.theme.monoFont
        font.pointSize: 8
    }
    Text {
        y: s.trackY + 12
        x: (s.notchX + s.x1) / 2 - width / 2
        text: "backlight"
        color: s.inDim ? s.theme.dim : s.theme.muted
        font.family: s.theme.monoFont
        font.pointSize: 8
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => s.moved(s.levelAt(mouse.x))
        onPositionChanged: mouse => { if (pressed) s.moved(s.levelAt(mouse.x)); }
        property int acc: 0
        onWheel: wheel => {
            acc += wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x;
            while (acc >= 120) { s.stepped(1); acc -= 120; }
            while (acc <= -120) { s.stepped(-1); acc += 120; }
        }
    }
}
