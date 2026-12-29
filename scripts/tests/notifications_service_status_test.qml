import QtQuick
import QtTest
import "../../singletons/NotificationServiceStatus.js" as Status

TestCase {
    name: "NotificationServiceStatus"

    function test_exactLifecycleMessages() {
        compare(Status.decode(" INFO quickshell.service.notifications: Starting notification server"), "unknown");
        compare(Status.decode(" WARN quickshell.service.notifications: Could not register notification server at org.freedesktop.Notifications, presumably because one is already registered."), "unavailable");
        compare(Status.decode(" INFO quickshell.service.notifications: Active notification server unregistered, attempting registration"), "unknown");
        compare(Status.decode(" INFO quickshell.service.notifications: Registered notification server with dbus."), "available");
        compare(Status.decode(" WARN quickshell.service.notifications: Could not connect to DBus. Notification service will not work."), "unavailable");
        compare(Status.decode(" WARN quickshell.service.notifications: Could not register Notification server object with DBus. Notification server will not work."), "unavailable");
    }

    function test_unrelatedLines() {
        compare(Status.decode(" INFO scene: Registered notification server with dbus."), null);
        compare(Status.decode(" INFO quickshell.service.notifications: Registered notification server with dbus. fixture"), null);
        compare(Status.decode(" DEBUG quickshell.service.notifications: fixture"), null);
    }

    function test_snapshotRevision() {
        compare(Status.snapshotState("unknown", 2, "available", 1), "unknown");
        compare(Status.snapshotState("unknown", 2, "available", 2), "available");
        compare(Status.snapshotState("unknown", 2, null, 2), "unknown");
    }
}
