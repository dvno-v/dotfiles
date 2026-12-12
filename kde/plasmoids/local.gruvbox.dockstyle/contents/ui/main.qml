pragma ComponentBehavior: Bound
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.status: PlasmaCore.Types.HiddenStatus
    preferredRepresentation: fullRepresentation

    // Plasma shows this handle only in edit mode, where it can be removed.
    fullRepresentation: Kirigami.Icon {
        implicitWidth: 32
        implicitHeight: 32
        source: "preferences-desktop-icons"
    }

    readonly property ContainmentItem panel: {
        for (let item = root.parent; item; item = item.parent) {
            if (item instanceof ContainmentItem) return item as ContainmentItem;
        }
        return null;
    }
    readonly property var manager: {
        if (!panel) return null;
        for (const applet of Plasmoid.containment.applets) {
            if (applet.pluginName === "org.kde.plasma.icontasks") return panel.itemFor(applet);
        }
        return null;
    }

    DockTasks {
        id: dock
        list: root.manager?.taskList ?? null
    }

    Timer {
        interval: 3000
        running: true
        onTriggered: {
            const rendered = dock.styles.filter(style => style?.usingGlyph && style.icon?.opacity === 0);
            const hidden = dock.styles.filter(style => style?.badge && !style.badge.active);
            console.info("Gruvbox Dock Style: drawn", rendered.map(style => style.symbol).join(","),
                         "count overlays disabled", hidden.length, "of", dock.tasks.length);
        }
    }
}
