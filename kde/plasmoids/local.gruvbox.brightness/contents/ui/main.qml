import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.kcmutils as KCM

PlasmoidItem {
    id: root

    Theme { id: th }
    Controller { id: core }

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: compactRepresentation
    toolTipMainText: "Brightness " + (core.dim > 0 ? "below the floor" : core.shownBacklight + "%")
    toolTipSubText: (core.dim > 0 ? "backlight at its minimum, extra dim " + core.dim + "%\n" : "")
        + "scroll to adjust · middle-click toggles extra dim"

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: "Configure Night Light…"
            icon.name: "redshift-status-on"
            onTriggered: KCM.KCMLauncher.openSystemSettings("kcm_nightlight")
        },
        PlasmaCore.Action {
            text: "Configure Displays…"
            icon.name: "preferences-desktop-display"
            onTriggered: KCM.KCMLauncher.openSystemSettings("kcm_kscreen")
        }
    ]

    // The keyboard backlight has no change signal, so refresh it while open.
    onExpandedChanged: () => { if (root.expanded) core.refreshKeyboard(); }
    Timer {
        interval: 3000
        repeat: true
        running: root.expanded
        onTriggered: core.refreshKeyboard()
    }

    // ---- Panel: a sun glyph that fills with the level, orange when deep ----
    compactRepresentation: MouseArea {
        id: compact

        property bool wasExpanded: false
        property int acc: 0

        Layout.minimumWidth: glyph.implicitWidth + 20
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Layout.fillHeight: true
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton

        onPressed: mouse => { if (mouse.button === Qt.LeftButton) wasExpanded = root.expanded; }
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) core.toggleDim();
            else root.expanded = !wasExpanded;
        }
        onWheel: wheel => {
            acc += wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x;
            while (acc >= 120) { core.step(1); acc -= 120; }
            while (acc <= -120) { core.step(-1); acc += 120; }
        }

        Text {
            id: glyph
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            text: core.dim > 0 ? th.iconDeep
                : core.shownBacklight >= 67 ? th.iconHigh
                : core.shownBacklight >= 34 ? th.iconMid : th.iconLow
            color: core.dim > 0 ? th.warn : compact.containsMouse ? th.fg : th.muted
            font.family: th.monoFont
            font.pointSize: 10
        }
    }

    // ---- Popup -------------------------------------------------------------
    fullRepresentation: Item {
        Layout.minimumWidth: 360
        Layout.preferredWidth: 360
        Layout.maximumWidth: 360
        Layout.minimumHeight: content.implicitHeight + 36
        Layout.preferredHeight: Layout.minimumHeight
        Layout.maximumHeight: Layout.minimumHeight

        PopupContent {
            id: content
            anchors { fill: parent; margins: 18 }
            theme: th
            ctl: core
        }
    }
}
