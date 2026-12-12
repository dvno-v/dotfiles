import QtQuick

// Pixel-style history graph: one flat column per sample, oldest on the left.
// Each column has a faint full-height slot behind it so the scale is visible
// even when usage is low.
Item {
    id: graph

    property var values: []        // percentages, 0..100
    required property color barColor
    property color slotColor: "#32302f"
    property int gap: 2

    readonly property real barWidth: values.length > 0
        ? (width - gap * (values.length - 1)) / values.length : 0

    Repeater {
        model: graph.values.length
        delegate: Item {
            required property int index
            readonly property real v: Math.max(0, Math.min(100, graph.values[index] || 0))
            x: index * (graph.barWidth + graph.gap)
            width: graph.barWidth
            height: graph.height

            Rectangle {
                anchors.fill: parent
                color: graph.slotColor
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Math.max(2, Math.round(parent.height * parent.v / 100))
                color: graph.barColor
                // Older samples fade towards the left.
                opacity: 0.35 + 0.65 * (parent.index + 1) / graph.values.length
            }
        }
    }
}
