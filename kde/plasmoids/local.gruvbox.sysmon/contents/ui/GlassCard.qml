pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

// Sample only the wallpaper behind this card. Never blur the text or graphs.
Item {
    id: card
    required property Item wallpaper
    required property color tint
    clip: true

    Loader {
        anchors.fill: parent
        active: !!card.wallpaper && card.wallpaper.width > 0 && card.wallpaper.height > 0
                && card.Window.window !== null && card.wallpaper.Window.window === card.Window.window
                && GraphicsInfo.api !== GraphicsInfo.Software && GraphicsInfo.api !== GraphicsInfo.Unknown
        sourceComponent: Item {
            id: backdrop
            // Include the area outside the edges so the blur doesn't fade at the border.
            readonly property int pad: 16
            ShaderEffectSource {
                id: sample
                anchors.fill: parent
                anchors.margins: -backdrop.pad
                visible: false
                sourceItem: card.wallpaper
                sourceRect: {
                    if (!sourceItem) return Qt.rect(0, 0, width, height);
                    // mapToItem alone doesn't notify when Plasma moves a parent.
                    for (let item = sample; item; item = item.parent) {
                        void item.x; void item.y; void item.scale;
                    }
                    return sample.mapToItem(sourceItem, 0, 0, width, height);
                }
            }
            MultiEffect {
                anchors.fill: sample
                source: sample
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: 16
                blur: 0.65
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        color: card.tint
        opacity: 0.92
    }
}
