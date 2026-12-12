import QtQuick
import QtQuick.Window

// A cat galloping along the panel. Click to make it sit down or set off again.
// The art is pre-rendered by tools/generate_sprites.py, so animating only moves
// a window across a texture. cellWidth, cellHeight and frameCount must match it.
Item {
    id: cat

    readonly property int cellWidth: 46
    readonly property int cellHeight: 28
    readonly property int frameCount: 12

    implicitWidth: cellWidth
    implicitHeight: cellHeight

    property bool running: true
    property int frame: 0

    readonly property real dpr: Screen.devicePixelRatio || 1
    // Shrinks to fit a thin panel; never grows past the size it was drawn for.
    readonly property real fit: width > 0 && height > 0
        ? Math.min(1, width / cellWidth, height / cellHeight) : 1
    // Whole device pixels per cell. The sprites are resampled once to exactly
    // this size and then drawn 1:1, which keeps them crisp at fractional scales.
    readonly property int deviceWidth: Math.max(1, Math.round(cellWidth * fit * dpr))
    readonly property int deviceHeight: Math.max(1, Math.round(cellHeight * fit * dpr))

    Item {
        id: viewport
        anchors.centerIn: parent
        width: cat.deviceWidth / cat.dpr
        height: cat.deviceHeight / cat.dpr
        clip: true
        opacity: cat.running ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140 } }

        Image {
            source: "../images/run.png"
            sourceSize: Qt.size(cat.deviceWidth * cat.frameCount, cat.deviceHeight)
            width: viewport.width * cat.frameCount
            height: viewport.height
            x: -cat.frame * viewport.width
            smooth: false
        }
    }

    Image {
        anchors.fill: viewport
        source: "../images/sit.png"
        sourceSize: Qt.size(cat.deviceWidth, cat.deviceHeight)
        opacity: 1 - viewport.opacity
        smooth: false
    }

    Timer {
        interval: 45
        repeat: true
        running: cat.running && cat.visible && (!cat.Window.window || cat.Window.window.visible)
        onTriggered: cat.frame = (cat.frame + 1) % cat.frameCount
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: cat.running = !cat.running
        Accessible.role: Accessible.Button
        Accessible.name: cat.running ? "Make the cat sit" : "Make the cat run"
    }
}
