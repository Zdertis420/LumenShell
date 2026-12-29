import QtQuick
import Quickshell
import Quickshell.Services.Notifications

QtObject {
    id: root

    required property Notification notification
    required property int defaultTimeout
    required property string timerStyle
    readonly property bool critical: notification?.urgency === NotificationUrgency.Critical
    property bool presented: false
    property bool displayed: false
    property int timeoutMs: 0
    property int remainingMs: 0
    signal closed()

    function startTimeout(): void {
        expiry.stop();
        // Quickshell 0.3 assigns the D-Bus milliseconds to this property directly.
        const timeout = notification.expireTimeout;
        const duration = timeout < 0 ? (critical ? 0 : defaultTimeout) : Math.round(timeout);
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
        if (presented && timeoutMs > 0 && timerStyle !== "none")
            updateRemaining();
        displayed = true;
        if (!presented && notification) {
            presented = true;
            startTimeout();
        }
    }

    function replace(): void {
        if (displayed && notification)
            Qt.callLater(root.restartIfTracked);
    }

    function restartIfTracked(): void {
        if (!displayed || !notification?.tracked)
            return;
        startTimeout();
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

        function onClosed() {
            expiry.stop();
            root.timeoutMs = 0;
            root.remainingMs = 0;
            root.closed();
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
