import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "PopupPolicy.js" as Policy

QtObject {
    id: root

    required property Notification notification
    required property int defaultTimeout
    required property string timerStyle
    required property double sequence
    readonly property double receivedAt: Date.now()
    readonly property bool critical: notification?.urgency === NotificationUrgency.Critical
    property bool presented: false
    property bool displayed: false
    property bool suppressed: false
    property bool replacementPending: false
    property bool pendingClear: false
    property int timeoutMs: 0
    property int remainingMs: 0
    signal closed(string outcome)
    signal replaced(var snapshot)

    function snapshot(): var {
        return { sequence: sequence, receivedAt: receivedAt,
                 source: notification?.appName || qsTr("Unknown application"),
                 summary: notification?.summary ?? "", body: notification?.body ?? "",
                 urgency: critical ? "critical" : notification?.urgency === NotificationUrgency.Low ? "low" : "normal" };
    }

    function startTimeout(): void {
        expiry.stop();
        // Quickshell 0.3 assigns the D-Bus milliseconds to this property directly.
        const timeout = notification.expireTimeout;
        const duration = Policy.timeout(timeout, critical, defaultTimeout);
        clock.restartMs();
        timeoutMs = Math.max(0, duration);
        remainingMs = timeoutMs;
        if (duration > 0) {
            expiry.interval = duration;
            expiry.start();
        }
    }

    function updateRemaining(): void {
        remainingMs = Math.max(0, timeoutMs - clock.elapsedMs());
    }

    property ElapsedTimer elapsedTimer: ElapsedTimer {
        id: clock
    }

    property Timer indicatorTimer: Timer {
        interval: root.timerStyle === "text" ? 100 : 33 // documented constant: visual refresh cadence in milliseconds.
        repeat: true
        triggeredOnStart: true
        running: root.displayed && root.timeoutMs > 0 && root.timerStyle !== "none"
        onTriggered: root.updateRemaining()
    }

    function present(): void {
        if (suppressed)
            return;
        if (presented && timeoutMs > 0 && timerStyle !== "none")
            updateRemaining();
        displayed = true;
        if (!presented && notification) {
            presented = true;
            startTimeout();
        }
    }

    function replace(): void {
        if (!replacementPending && notification) {
            replacementPending = true;
            Qt.callLater(root.flushReplacement);
        }
    }

    function flushReplacement(): void {
        if (!replacementPending || !notification)
            return;
        replacementPending = false;
        if ((displayed || suppressed) && notification.tracked)
            startTimeout();
        replaced(snapshot());
    }

    function suppress(): void {
        if (suppressed)
            return;
        suppressed = true;
        displayed = false;
        if (!presented && notification) {
            presented = true;
            startTimeout();
        }
    }

    property Timer expiryTimer: Timer {
        id: expiry

        onTriggered: {
            root.remainingMs = 0;
            root.notification?.expire();
        }
    }

    property Connections notificationEvents: Connections {
        target: root.notification

        function onClosed(reason) {
            root.flushReplacement();
            expiry.stop();
            root.displayed = false;
            root.timeoutMs = 0;
            root.remainingMs = 0;
            root.closed(reason === NotificationCloseReason.Expired ? "expired" : reason === NotificationCloseReason.Dismissed ? "dismissed" : "withdrawn");
            root.notification = null;
        }

        function onAppNameChanged() {
            root.replace();
        }

        function onSummaryChanged() {
            root.replace();
        }

        function onBodyChanged() {
            root.replace();
        }

        function onUrgencyChanged() {
            root.replace();
        }

        function onExpireTimeoutChanged() {
            root.replace();
        }

        function onHintsChanged() {
            root.replace();
        }

        function onAppIconChanged() {
            root.replace();
        }

        function onActionsChanged() {
            root.replace();
        }

        function onResidentChanged() {
            root.replace();
        }

        function onTransientChanged() {
            root.replace();
        }

        function onHasActionIconsChanged() {
            root.replace();
        }

        function onDesktopEntryChanged() {
            root.replace();
        }

        function onImageChanged() {
            root.replace();
        }

        function onHasInlineReplyChanged() {
            root.replace();
        }

        function onInlineReplyPlaceholderChanged() {
            root.replace();
        }
    }
}
