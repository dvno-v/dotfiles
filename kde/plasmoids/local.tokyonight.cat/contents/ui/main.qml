import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation
    toolTipMainText: "Night Cat"
    toolTipSubText: "Click to make it sit or run"
    fullRepresentation: Item {
        implicitWidth: 46
        implicitHeight: 28
        Layout.minimumWidth: 46
        Layout.preferredWidth: 46
        Layout.maximumWidth: 46
        Layout.minimumHeight: 20
        Cat {
            anchors.fill: parent
        }
    }
}
