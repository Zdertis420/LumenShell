import QtQuick
import QtTest
import "../../modules/notifications" as Notifications
import "../../modules/notifications/PopupPolicy.js" as Policy

TestCase {
    id: test
    name: "NotificationHistory"

    Component {
        id: storeComponent
        Notifications.HistoryStore { historyLimit: 2 }
    }

    property var store

    function init() { store = createTemporaryObject(storeComponent, test); }

    function snapshot(sequence, summary) {
        return { sequence: sequence, source: "Fixture", summary: summary,
                 body: "<literal>", receivedAt: sequence, urgency: "normal" };
    }

    function test_identityAndReadTransitions() {
        store.add(snapshot(1, "First"), false);
        store.add(snapshot(2, "Second"), false);
        compare(store.entries.count, 2);
        compare(store.entries.get(0).sequence, 2);
        compare(store.unreadCount, 2);
        store.markAllRead();
        compare(store.unreadCount, 0);
        store.replace(snapshot(1, "Changed"), false);
        compare(store.entries.get(1).summary, "Changed");
        compare(store.entries.get(1).sequence, 1);
        compare(store.unreadCount, 1);
        store.replace(snapshot(1, "Changed while open"), true);
        compare(store.unreadCount, 0);
    }

    function test_nativeCloseAndTrim() {
        for (let i = 1; i <= 5; i++)
            store.add(snapshot(i, "Fixture"), false);
        store.close(4, "expired");
        store.close(2, "dismissed");
        compare(store.unreadCount, 4);
        store.close(5, "expired");
        compare(store.entries.count, 4);
        compare(store.closedCount, 2);
        compare(store.indexOf(2), -1);
        verify(store.indexOf(1) >= 0);
        verify(store.indexOf(3) >= 0);
        store.historyLimit = 1;
        compare(store.closedCount, 1);
        compare(store.entries.get(0).sequence, 5);
        store.close(1, "withdrawn");
        compare(store.indexOf(1), -1);
    }

    function test_allActiveExempt() {
        for (let i = 1; i <= 256; i++)
            store.add(snapshot(i, "Fixture"), false);
        compare(store.entries.count, 256);
        compare(store.unreadCount, 256);
        compare(store.closedCount, 0);
        store.historyLimit = 1;
        compare(store.entries.count, 256);
    }

    function test_clearAndSnapshot() {
        store.add(snapshot(1, "Fixture"), false);
        store.add(snapshot(2, "Fixture"), false);
        store.close(1, "expired");
        const keys = store.keys();
        store.add(snapshot(3, "New arrival"), false);
        for (const sequence of keys)
            store.remove(sequence);
        store.close(2, "dismissed");
        store.close(2, "withdrawn");
        compare(store.entries.count, 1);
        compare(store.entries.get(0).sequence, 3);
        compare(store.unreadCount, 1);
        compare(store.closedCount, 0);
    }

    function test_interruptionPolicy() {
        for (const center of [false, true]) {
            for (const dnd of [false, true]) {
                for (const critical of [false, true]) {
                    for (const bypass of [false, true]) {
                        compare(Policy.suppressed(false, center, dnd, critical, bypass), center || (dnd && !(critical && bypass)));
                        verify(Policy.suppressed(true, center, dnd, critical, bypass));
                    }
                }
            }
        }
        compare(Policy.timeout(-1, false, 5000), 5000);
        compare(Policy.timeout(-1, true, 5000), 0);
        compare(Policy.timeout(1500, true, 5000), 1500);
        compare(Policy.timeout(0, false, 5000), 0);
    }
}
