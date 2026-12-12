import QtQuick
import QtQuick.Layouts

// One stat: label, detail and percentage on top, history bars below.
ColumnLayout {
    id: block

    required property var theme
    property string label
    property string detail
    property real percent: 0
    property var history: []
    property color barColor: theme.accent

    spacing: 10

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Text {
            text: block.label
            color: block.barColor
            font.family: block.theme.monoFont
            font.pointSize: 9
            font.weight: Font.Bold
            font.letterSpacing: 1.5
            Layout.alignment: Qt.AlignBaseline
        }
        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignBaseline
            text: block.detail
            elide: Text.ElideRight
            color: block.theme.muted
            font.family: block.theme.monoFont
            font.pointSize: 9
        }
        Text {
            Layout.alignment: Qt.AlignBaseline
            text: Math.round(block.percent) + "%"
            color: block.theme.fg
            font.family: block.theme.monoFont
            font.pointSize: 15
            font.weight: Font.ExtraBold
        }
    }

    HistoryBars {
        Layout.fillWidth: true
        Layout.preferredHeight: 34
        values: block.history
        barColor: block.barColor
        slotColor: block.theme.bg1
    }
}
