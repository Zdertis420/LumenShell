import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    required property var api
    property var handles: []
    property var catalog: null

    IpcHandler {
        function add(metric: string, selection: string, interval: int) : int {
            const handle = root.api.monitoring.subscribe(metric, JSON.parse(selection), interval);
            if (!handle)
                return -1;

            root.handles = root.handles.concat([handle]);
            return root.handles.length - 1;
        }

        function readings() : string {
            return JSON.stringify(root.handles.map((handle) => {
                return handle.reading;
            }));
        }

        function update(index: int, selection: string, interval: int) : bool {
            return root.handles[index].update(JSON.parse(selection), interval);
        }

        function discover() : string {
            root.api.monitoring.sources([], (result) => {
                return root.catalog = result;
            });
            return "queued";
        }

        function sources() : string {
            return JSON.stringify(root.catalog);
        }

        function release() : string {
            for (const handle of root.handles) handle.release()
            root.handles = [];
            return "ok";
        }

        target: "monitoring-test"
    }

}
