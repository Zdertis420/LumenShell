pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Scope {
    id: root

    required property var api
    readonly property var settings: api.settings.values
    readonly property int activeLimit: 256 // documented constant: bound the active notification queue.
    property list<Notice> active: []
    property list<Notice> shown: []
    property Notice focused: null
    readonly property var namedScreen: Quickshell.screens.find(s => s.name === settings.screen) ?? null
    readonly property bool missingScreen: settings.screen !== "" && namedScreen === null

    onMissingScreenChanged: {
        if (missingScreen)
            api.log.warn("screen: configured output is unavailable");
    }

    NotificationServer {
        keepOnReload: false
        onNotification: notice => root.receive(notice)
    }

    Component {
        id: entry

        Notice {
            id: trackedEntry

            defaultTimeout: root.settings.defaultTimeoutMs
            timerStyle: root.settings.timerStyle ?? "none"
            onClosed: root.remove(trackedEntry)
            onCriticalChanged: {
                if (root.active.includes(trackedEntry))
                    root.reconcile(trackedEntry);
            }
        }
    }

    function receive(notice: Notification): void {
        const existing = active.find(item => item.notification === notice);
        if (existing) {
            existing.replace();
            reconcile(existing);
            return;
        }
        if (active.length >= activeLimit) {
            api.log.warn("Notification capacity reached");
            return;
        }
        notice.tracked = true;
        const item = entry.createObject(root, { "notification": notice });
        active = active.concat([item]);
        reconcile(item);
    }

    function remove(item: Notice): void {
        active = active.filter(candidate => candidate !== item);
        reconcile(null);
        item.destroy();
    }

    function reconcile(incoming: Notice): void {
        const capacity = (stackLoader.item as NotificationStack)?.capacity ?? 0;
        const next = shown.filter(item => active.includes(item)).slice(0, capacity);
        if (incoming?.critical && !next.includes(incoming) && next.length === capacity) {
            const oldest = active.find(item => !item.critical && next.includes(item));
            if (oldest)
                next[next.indexOf(oldest)] = incoming;
        }
        for (const item of active) {
            if (next.length >= capacity)
                break;
            if (!next.includes(item))
                next.push(item);
        }
        if (!next.includes(focused))
            focused = null;
        for (const item of shown) {
            if (!next.includes(item))
                item.displayed = false;
        }
        shown = next;
    }

    LazyLoader {
        id: stackLoader

        active: root.active.length > 0 && Quickshell.screens.length > 0
        onItemChanged: root.reconcile(null)

        NotificationStack {
            api: root.api
            wantedScreen: root.namedScreen
            notices: root.shown
            focusedNotice: root.focused
            onCapacityChanged: root.reconcile(null)
            onDismissFocused: root.focused?.notification.dismiss()
            onVisibleChanged: {
                if (!visible)
                    root.focused = null;
            }
        }
    }

    Component.onCompleted: {
        api.commands.handler = name => {
            if (name === "focus" && root.shown.length > 0) {
                root.focused = root.active.slice().reverse().find(item => root.shown.includes(item)) ?? null;
                return "focused";
            }
            return "";
        };
        if (missingScreen)
            api.log.warn("screen: configured output is unavailable");
    }

    Component.onDestruction: {
        for (const item of active.slice())
            item.notification?.dismiss();
    }
}
