import QtQuick
import Quickshell

Scope {
    required property var api

    Component.onCompleted: {
        const handle = api.monitoring.subscribe("ram", {
        }, 1);
        api.log.info("monitoring denied: " + (handle === null));
        api.monitoring.sources([], (result) => {
            return api.log.info("source discovery: " + result.state);
        });
    }
}
