import QtQuick

// Gruvbox Material, same values as the other local.gruvbox widgets.
QtObject {
    readonly property color bg: "#282828"
    readonly property color bg0: "#1d2021"
    readonly property color bg1: "#32302f"
    readonly property color bg2: "#45403d"
    readonly property color fg: "#d4be98"
    readonly property color muted: "#a89984"
    readonly property color dim: "#7c6f64"
    readonly property color accent: "#7daea3"
    readonly property color yellow: "#d8a657"
    readonly property color warn: "#e78a4e"
    readonly property color ok: "#a9b665"
    readonly property color danger: "#ea6962"
    readonly property string monoFont: "JetBrainsMono Nerd Font"

    // Nerd Font (Material Design) glyphs, checked by rendering the font.
    readonly property string iconLow: String.fromCodePoint(0xF00DE)    // sun, empty centre
    readonly property string iconMid: String.fromCodePoint(0xF00DF)    // sun, half filled
    readonly property string iconHigh: String.fromCodePoint(0xF00E0)   // sun, full
    readonly property string iconDeep: String.fromCodePoint(0xF00DD)   // sun with a moon inside
    readonly property string iconNight: String.fromCodePoint(0xF0594)  // moon and stars
    readonly property string iconKeyboard: String.fromCodePoint(0xF030C)
}
