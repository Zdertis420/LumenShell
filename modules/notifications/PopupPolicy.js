.pragma library

function suppressed(alreadySuppressed, centerOpen, dnd, critical, bypass) {
    return alreadySuppressed || centerOpen || (dnd && !(critical && bypass));
}

function timeout(senderTimeout, critical, defaultTimeout) {
    return senderTimeout < 0 ? (critical ? 0 : defaultTimeout) : Math.max(0, Math.round(senderTimeout));
}
