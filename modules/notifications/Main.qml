pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "PopupPolicy.js" as Policy
import "CenterGeometry.js" as Geometry

Scope {
    id: root

    required property var api
    readonly property var settings: api.settings.values
    readonly property int activeLimit: 256 // documented constant: bound the active notification queue.
    property list<Notice> active: []
    property list<Notice> shown: []
    property Notice focused: null
    property double nextSequence: 0
    property bool centerOpen: false
    readonly property bool doNotDisturb: settings.doNotDisturb ?? false
    readonly property bool criticalBypass: settings.allowCriticalDuringDnd ?? true
    property bool dndPending: false
    property bool dndFailed: false
    onDoNotDisturbChanged: reconcile(null)
    onCriticalBypassChanged: reconcile(null)
    property var invokingSlot: null
    property var selectedDisplay: null
    property bool awaitingDisplay: false
    property int displayRequestRevision: 0
    property var centerScrollAnchor: null
    readonly property string configuredCenterScreen: settings.centerScreen ?? ""
    readonly property bool missingCenterScreen: configuredCenterScreen !== "" && !Quickshell.screens.some(s => s.name === configuredCenterScreen)
    readonly property string invokingScreenName: invokingSlot?.anchorRect ? invokingSlot.screenName : ""
    readonly property var centerDisplay: Geometry.selectScreen(Quickshell.screens, configuredCenterScreen, invokingScreenName, selectedDisplay?.name ?? "", "", true)
    onCenterDisplayChanged: {
        if (centerOpen && !centerDisplay && !awaitingDisplay) {
            Qt.callLater(() => {
                if (centerOpen && !centerDisplay && !awaitingDisplay)
                    resolveCenterDisplay();
            });
        }
    }
    onConfiguredCenterScreenChanged: {
        selectedDisplay = null;
        if (centerOpen)
            resolveCenterDisplay();
    }
    onMissingCenterScreenChanged: {
        if (missingCenterScreen) {
            selectedDisplay = null;
            api.log.warn("centerScreen: configured output is unavailable");
            if (centerOpen)
                resolveCenterDisplay();
        }
    }
    onCenterOpenChanged: {
        if (!centerOpen) {
            displayRequestRevision++;
            awaitingDisplay = false;
            selectedDisplay = null;
            centerScrollAnchor = null;
        }
    }
    readonly property string serviceState: api.modules.list.find(record => record.id === "notifications")?.notificationServiceState ?? "unknown"
    readonly property var namedScreen: Quickshell.screens.find(s => s.name === settings.screen) ?? null
    readonly property bool missingScreen: settings.screen !== "" && namedScreen === null

    HistoryStore {
        id: history
        historyLimit: root.settings.historyLimit ?? 100 // documented constant: closed-history default from manifest.
    }

    QtObject {
        id: facade
        readonly property int unreadCount: history.unreadCount
        readonly property bool doNotDisturb: root.doNotDisturb
        readonly property bool centerOpen: root.centerOpen
        readonly property string serviceState: root.serviceState
        function toggleFromBell(slot) { return root.toggleFromBell(slot); }
    }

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
            onClosed: outcome => root.remove(trackedEntry, outcome)
            onReplaced: snapshot => {
                history.replace(snapshot, root.centerOpen);
                root.reconcile(trackedEntry);
            }
        }
    }

    function receive(notice: Notification): void {
        const existing = active.find(item => item.notification === notice);
        if (existing) {
            existing.replace();
            return;
        }
        if (active.length >= activeLimit) {
            api.log.warn("Notification capacity reached");
            return;
        }
        notice.tracked = true;
        const item = entry.createObject(root, { "notification": notice, "sequence": ++nextSequence });
        history.add(item.snapshot(), centerOpen);
        suppressIfNeeded(item, false);
        active = active.concat([item]);
        reconcile(item);
    }

    function remove(item: Notice, outcome: string): void {
        if (item.pendingClear)
            history.remove(item.sequence);
        else
            history.close(item.sequence, outcome);
        active = active.filter(candidate => candidate !== item);
        reconcile(null);
        item.destroy();
    }

    function clearSequence(sequence): void {
        const item = active.find(candidate => candidate.sequence === sequence);
        if (item?.pendingClear)
            return;
        if (item) {
            item.pendingClear = true;
            history.remove(sequence);
            item.notification?.dismiss();
        } else {
            history.remove(sequence);
        }
    }

    function clearAll(): void {
        for (const sequence of history.keys())
            clearSequence(sequence);
    }

    function suppressIfNeeded(item: Notice, openingCenter: bool): void {
        if (!item.suppressed && Policy.suppressed(false, centerOpen || openingCenter, doNotDisturb, item.critical, criticalBypass)) {
            if (focused === item)
                focused = null;
            item.suppress();
        }
    }

    function reconcile(incoming: Notice, openingCenter = false): void {
        for (const item of active)
            suppressIfNeeded(item, openingCenter);
        const capacity = (stackLoader.item as NotificationStack)?.capacity ?? 0;
        const eligible = active.filter(item => !item.suppressed);
        const next = shown.filter(item => eligible.includes(item)).slice(0, capacity);
        if (incoming?.critical && eligible.includes(incoming) && !next.includes(incoming) && next.length === capacity) {
            const oldest = active.find(item => !item.critical && next.includes(item));
            if (oldest)
                next[next.indexOf(oldest)] = incoming;
        }
        for (const item of eligible) {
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

    function toggleCenter(): string {
        if (centerOpen) {
            centerOpen = false;
            selectedDisplay = null;
            return "closed";
        }
        if (Quickshell.screens.length === 0)
            return "unavailable";
        focused = null;
        history.markAllRead();
        reconcile(null, true);
        selectedDisplay = configuredCenterScreen ? null : Quickshell.screens.find(s => s.name === invokingScreenName) ?? null;
        resolveCenterDisplay();
        centerOpen = true;
        return "opened";
    }

    function resolveCenterDisplay(): void {
        const revision = ++displayRequestRevision;
        if (centerDisplay) {
            awaitingDisplay = false;
            return;
        }
        awaitingDisplay = true;
        api.modules.focusedOutput(name => {
            if (!root.centerOpen || revision !== root.displayRequestRevision)
                return;
            root.selectedDisplay = Geometry.selectScreen(Quickshell.screens, root.configuredCenterScreen, root.invokingScreenName, name, "");
            root.awaitingDisplay = false;
        });
    }

    function toggleFromBell(slot): string {
        if (!slot?.anchorRect || slot.anchorRect.width <= 0 || slot.anchorRect.height <= 0)
            return "unavailable";
        const display = Quickshell.screens.find(s => s.name === slot.screenName);
        if (!display)
            return "unavailable";
        if (centerOpen && !settings.centerScreen && centerDisplay !== display) {
            invokingSlot = slot;
            selectedDisplay = display;
            displayRequestRevision++;
            awaitingDisplay = false;
            return "opened";
        }
        invokingSlot = slot;
        return toggleCenter();
    }

    function toggleDnd(): void {
        if (dndPending)
            return;
        dndPending = true;
        dndFailed = false;
        const complete = result => {
            root.dndPending = false;
            if (result.state !== "ok") {
                root.dndFailed = true;
                root.api.log.warn("doNotDisturb: preference write failed");
            }
        };
        if (doNotDisturb)
            api.settings.reset("doNotDisturb", complete);
        else
            api.settings.set("doNotDisturb", true, complete);
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (Quickshell.screens.length === 0)
                root.centerOpen = false;
            if (!Quickshell.screens.includes(root.selectedDisplay))
                root.selectedDisplay = null;
            if (root.centerOpen && !root.centerDisplay)
                root.resolveCenterDisplay();
        }
    }

    LazyLoader {
        id: centerLoader
        active: root.centerOpen && !root.awaitingDisplay && root.centerDisplay !== null
        NotificationCenter {
            api: root.api
            store: history
            serviceState: root.serviceState
            wantedScreen: root.centerDisplay
            invokingEdge: root.invokingSlot?.screenName === root.centerDisplay?.name ? root.invokingSlot?.edge ?? "" : ""
            invokingRect: root.invokingSlot?.screenName === root.centerDisplay?.name ? root.invokingSlot?.anchorRect ?? null : null
            initialScrollAnchor: root.centerScrollAnchor
            onScrollAnchorChanged: anchor => {
                if (root.centerOpen)
                    root.centerScrollAnchor = anchor;
            }
            onCloseRequested: root.centerOpen = false
            onClearRequested: sequence => root.clearSequence(sequence)
            onClearAllRequested: root.clearAll()
            doNotDisturb: root.doNotDisturb
            dndPending: root.dndPending
            dndFailed: root.dndFailed
            onDndRequested: root.toggleDnd()
        }
    }

    LazyLoader {
        id: backdropLoader
        active: root.centerOpen && root.settings.centerCloseOnOutside && root.centerDisplay !== null
        CenterBackdrop {
            screen: root.centerDisplay
            onCloseRequested: root.centerOpen = false
        }
    }

    LazyLoader {
        id: stackLoader

        active: root.active.some(item => !item.suppressed) && Quickshell.screens.length > 0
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
        api.shared = facade;
        api.commands.handler = name => {
            if (name === "toggle-center") {
                if (!root.centerOpen)
                    root.invokingSlot = null;
                if (!root.centerOpen)
                    root.selectedDisplay = null;
                return root.toggleCenter();
            }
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
        centerOpen = false;
        api.shared = null;
        for (const item of active.slice())
            item.notification?.dismiss();
    }
}
