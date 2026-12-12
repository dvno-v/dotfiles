pragma ComponentBehavior: Bound
import QtQuick

// Keep one style per delegate, even as Plasma moves and groups windows.
// Only reconcile after the task manager has finished updating its children.
Item {
    id: dock
    required property Item list
    readonly property var tasks: list?.children.filter(item => "appId" in item && "tasksRoot" in item) ?? []
    property var styles: []
    readonly property Component factory: Component { TaskStyle {} }

    function sync() {
        const keep = [];
        for (const style of styles) {
            if (style && style.task && tasks.includes(style.task)) {
                keep.push(style);
            } else if (style) {
                if (!list && style.task) style.styling = false;
                style.destroy();
            }
        }
        for (const task of tasks) {
            if (!keep.some(style => style.task === task)) {
                const style = factory.createObject(dock, {task});
                if (style) keep.push(style);
            }
        }
        styles = keep;
    }
    onTasksChanged: Qt.callLater(sync)
    Component.onDestruction: {
        for (const style of styles) {
            if (style?.task) style.styling = false;
        }
    }
}
