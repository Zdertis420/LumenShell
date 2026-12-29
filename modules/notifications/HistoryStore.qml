import QtQuick
import QtQml.Models

QtObject {
    id: root

    property int historyLimit: 100 // documented constant: closed-history default from manifest.
    readonly property ListModel entries: ListModel {}
    property int unreadCount: 0
    property int closedCount: 0

    onHistoryLimitChanged: trim()

    function indexOf(sequence): int {
        for (let i = 0; i < entries.count; i++) {
            if (entries.get(i).sequence === sequence)
                return i;
        }
        return -1;
    }

    function keys(): var {
        const sequences = [];
        for (let i = 0; i < entries.count; i++)
            sequences.push(entries.get(i).sequence);
        return sequences;
    }

    function add(snapshot, read): void {
        entries.insert(0, { sequence: snapshot.sequence, source: snapshot.source,
                            summary: snapshot.summary, body: snapshot.body,
                            receivedAt: snapshot.receivedAt, urgency: snapshot.urgency,
                            read: read, active: true, outcome: "" });
        if (!read)
            unreadCount++;
    }

    function replace(snapshot, read): void {
        const index = indexOf(snapshot.sequence);
        if (index < 0 || !entries.get(index).active)
            return;
        if (entries.get(index).read !== read)
            unreadCount += read ? -1 : 1;
        entries.set(index, { source: snapshot.source, summary: snapshot.summary,
                             body: snapshot.body, urgency: snapshot.urgency, read: read });
    }

    function markAllRead(): void {
        for (let i = 0; i < entries.count; i++) {
            if (!entries.get(i).read)
                entries.setProperty(i, "read", true);
        }
        unreadCount = 0;
    }

    function remove(sequence): void {
        const index = indexOf(sequence);
        if (index < 0)
            return;
        const row = entries.get(index);
        if (!row.active)
            closedCount--;
        if (!row.read)
            unreadCount--;
        entries.remove(index);
    }

    function close(sequence, outcome): void {
        const index = indexOf(sequence);
        if (index < 0 || !entries.get(index).active)
            return;
        if (outcome === "withdrawn") {
            remove(sequence);
            return;
        }
        if (outcome === "dismissed" && !entries.get(index).read) {
            entries.setProperty(index, "read", true);
            unreadCount--;
        }
        entries.set(index, { active: false, outcome: outcome });
        closedCount++;
        trim();
    }

    function trim(): void {
        const limit = Math.max(1, Math.min(500, historyLimit)); // documented constant: closed-history bounds from manifest.
        for (let i = entries.count - 1; i >= 0 && closedCount > limit; i--) {
            if (!entries.get(i).active)
                remove(entries.get(i).sequence);
        }
    }
}
