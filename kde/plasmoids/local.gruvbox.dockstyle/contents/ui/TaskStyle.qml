pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami

Item {
    id: style
    required property var task
    property bool styling: true

    // In Plasma 6.8 the unread-count loader owns the task's Kirigami.Icon.
    // Audio, startup animation and download progress use separate items.
    readonly property Loader badge: task?.children.find(
        item => item instanceof Loader && item.source.toString().endsWith("TaskBadgeOverlay.qml")) ?? null
    readonly property Item icon: badge?.children.find(item => item instanceof Kirigami.Icon) ?? null

    function symbolFor(value) {
        const id = String(value ?? "").toLowerCase().trim().split(/[?#]/)[0]
                   .replace(/\/+$/, "").split(/[/:]/).pop().replace(/\.desktop$/, "");
        switch (id) {
        case "zen": case "zen-browser": case "zen browser": case "app.zen_browser.zen": case "browser": return "zen";
        case "org.kde.dolphin": case "dolphin": case "filemanager": case "file manager": return "folder";
        case "kitty": case "net.kovidgoyal.kitty": return "terminal";
        case "discord": case "com.discordapp.discord":
        case "vesktop": case "dev.vencord.vesktop": return "chat";
        case "code": case "code-oss": case "com.visualstudio.code": return "code";
        case "steam": case "com.valvesoftware.steam": return "steam";
        default: return "";
        }
    }

    // Preferred launchers may have a generic app ID until they open a window.
    readonly property string symbol: task ? symbolFor(task.appId)
        || symbolFor(task.model?.LauncherUrlWithoutIcon)
        || symbolFor(task.model?.LauncherUrl)
        || symbolFor(task.appName) : ""

    Binding {
        target: style.badge
        property: "active"
        when: style.styling && !!style.badge && !!style.icon
        value: false
    }

    // Render our SVG directly, bypassing Plasma's theme lookup for "folder".
    // Keep the task manager in charge of the original icon and its drag image.
    Image {
        id: glyph
        parent: style.badge
        anchors.fill: parent
        visible: style.styling && !!style.icon && status === Image.Ready
        source: style.symbol ? Qt.resolvedUrl("../icons/" + style.symbol + ".svg") : ""
        sourceSize: Qt.size(96, 96)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        opacity: style.task?.highlighted ? 1 : 0.96
    }
    readonly property bool usingGlyph: glyph.visible && glyph.status === Image.Ready
    Binding {
        target: style.icon
        property: "opacity"
        when: style.styling && !!style.icon && style.usingGlyph
        value: 0
    }

    // Preserve luminance detail on unfamiliar icons, including square ones.
    Loader {
        parent: style.badge
        anchors.fill: parent
        active: style.styling && !!style.icon && !style.symbol && GraphicsInfo.api !== GraphicsInfo.Software
        sourceComponent: MultiEffect {
            source: ShaderEffectSource {
                sourceItem: style.icon
                hideSource: true
            }
            autoPaddingEnabled: false
            colorization: 1
            colorizationColor: "#d4be98"
            brightness: 0.12
        }
    }
}
