import QtQuick
import org.kde.plasma.workspace.dbus as DBus

// D-Bus properties as a plain JS object (`data`), rebuilt from the refresh
// and PropertiesChanged signals. Bindings on the raw property map turned out
// unreliable (values stayed stale), while the signals always arrive.
DBus.Properties {
    id: m

    property var data: ({})

    busType: DBus.BusType.Session

    // Numbers arrive wrapped ({value: n}) on refresh and bare on changes.
    function unwrap(v) {
        return (v !== null && v !== undefined && typeof v === "object" && v.value !== undefined) ? v.value : v;
    }

    onRefreshed: {
        const d = {};
        for (const k of properties.keys()) d[k] = unwrap(properties[k]);
        data = d;
    }
    onPropertiesChanged: (iface, changed, invalidated) => {
        const d = Object.assign({}, data);
        for (const k in changed) d[k] = unwrap(changed[k]);
        data = d;
    }
}
