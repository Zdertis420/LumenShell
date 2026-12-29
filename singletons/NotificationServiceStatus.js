.pragma library

// Match only complete, known native registration messages. Other logs may contain notices.
function decode(line) {
    const clean = line.replace(/\x1b\[[0-9;]*m/g, "");
    const match = /^\s*(INFO|WARN|ERROR)\s+quickshell\.service\.notifications:\s+(.*)$/.exec(clean);
    if (!match)
        return null;
    switch (match[2].trim()) {
    case "Starting notification server":
    case "Active notification server unregistered, attempting registration":
        return "unknown";
    case "Registered notification server with dbus.":
        return "available";
    case "Could not register notification server at org.freedesktop.Notifications, presumably because one is already registered.":
    case "Could not connect to DBus. Notification service will not work.":
    case "Could not register Notification server object with DBus. Notification server will not work.":
        return "unavailable";
    default:
        return null;
    }
}

function snapshotState(current, revision, snapshot, snapshotRevision) {
    return revision === snapshotRevision && snapshot !== null ? snapshot : current;
}
