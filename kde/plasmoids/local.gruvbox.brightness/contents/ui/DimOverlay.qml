import QtQuick
import QtQuick.Window
import org.kde.layershell 1.0 as LayerShell

// One per screen: a fullscreen black layer-shell surface on the overlay
// layer. It has an empty input region (WindowTransparentForInput), so
// clicks, scrolling and keyboard go straight through to whatever is below.
Window {
    id: overlay

    property real alpha: 0
    property var targetScreen: null

    screen: targetScreen
    width: targetScreen ? targetScreen.width : 100
    height: targetScreen ? targetScreen.height : 100
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
    color: Qt.rgba(0, 0, 0, alpha)

    LayerShell.Window.scope: "gruvbox-deep-dim"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
                             | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.activateOnShow: false

    visible: true
}
