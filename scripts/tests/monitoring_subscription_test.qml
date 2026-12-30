import "../../singletons"
import QtQuick
import Quickshell

// The Quickshell types are statically registered by qs on some distributions.
// Run this fixture through the real, offscreen Quickshell runtime.
ShellRoot {
    id: test

    property var requests: []
    property var handles: []
    property var oldRequest: null
    property var timedOutRequest: null
    property int step: 0

    function latest(group) {
        return requests.filter((req) => {
            return req.input.group === group;
        }).pop();
    }

    function diskResult(path, time, value) {
        return {
            "state": "ok",
            "data": {
                "measurements": [{
                    "metric": "disk",
                    "sourceId": "mount:" + path,
                    "sourceLabel": path,
                    "unit": "bytes",
                    "state": "available",
                    "value": value,
                    "total": 100,
                    "observedAtMs": time
                }]
            }
        };
    }

    function check(condition, message) {
        if (!condition)
            throw new Error(message);

    }

    function complete(success, message) {
        Monitoring.releaseOwner(owner);
        if (success)
            console.log("MONITORING_SUBSCRIPTIONS_PASS");
        else
            console.error("MONITORING_SUBSCRIPTIONS_FAIL: " + message);
        Quickshell.execDetached(["kill", "-TERM", String(Quickshell.processId)]);
    }

    Component.onCompleted: {
        check(Monitoring.valid("gpu-load", {
            "device": "gpu:pci:0000:03:00.0"
        }, 1), "valid PCI selector rejected");
        check(!Monitoring.valid("gpu-load", {
            "device": "gpu:pci:"
        }, 1), "malformed PCI selector accepted");
        check(!Monitoring.valid("disk", {
            "mount": "relative"
        }, 1), "relative mount accepted");
        Monitoring.transport = (program, args, input, timeout, callback, tag, retain) => {
            const req = response.createObject(test, {
                "input": input,
                "callback": callback
            });
            test.requests = test.requests.concat([req]);
            return req;
        };
        handles = [Monitoring.subscribe(owner, "ram", {
        }, 2), Monitoring.subscribe(owner, "ram", {
        }, 1), Monitoring.subscribe(owner, "swap", {
        }, 2)];
        timer.start();
    }

    QtObject {
        id: owner

        property bool alive: true
        property var log: ({
            "warn": function() {
            }
        })
    }

    Component {
        id: response

        QtObject {
            property var input
            property var callback

            signal reaped()

            function cancel() {
                reaped();
            }

            function finish(result) {
                callback(result);
                reaped();
            }

        }

    }

    Timer {
        id: timer

        interval: 150
        repeat: true
        onTriggered: {
            try {
                if (test.step === 0) {
                    test.check(test.requests.length === 1, "duplicate shared observation");
                    test.check(test.requests[0].input.group === "memory" && test.requests[0].input.requests.length === 2, "wrong memory group");
                    test.check(test.requests[0].input.budgetMs === 1000, "fastest interval was not selected");
                    test.requests[0].finish({
                        "state": "ok",
                        "data": {
                            "measurements": [{
                                "metric": "ram",
                                "sourceId": "system:ram",
                                "sourceLabel": "RAM",
                                "unit": "bytes",
                                "state": "available",
                                "value": 0,
                                "total": 10,
                                "observedAtMs": Date.now()
                            }, {
                                "metric": "swap",
                                "sourceId": "system:swap",
                                "state": "disabled",
                                "value": null,
                                "total": 0,
                                "observedAtMs": null
                            }]
                        }
                    });
                } else if (test.step === 1) {
                    test.check(test.handles[0].reading.state === "available", "first consumer unavailable");
                    test.check(test.handles[1].reading.value === 0, "second consumer lost zero reading");
                    test.check(test.handles[2].reading.state === "disabled", "swap state lost");
                    for (const handle of test.handles) handle.release()
                    test.handles = [Monitoring.subscribe(owner, "disk", {
                        "mount": "/"
                    }, 1)];
                } else if (test.step === 2) {
                    test.oldRequest = test.latest("disk:/");
                    test.check(test.oldRequest !== undefined, "disk request missing");
                    test.check(test.handles[0].update({
                        "mount": "/other"
                    }, 1), "valid selection rejected");
                    test.oldRequest.callback(test.diskResult("/", Date.now(), 99));
                } else if (test.step === 3) {
                    test.check(test.handles[0].reading.sourceId === "mount:/other", "late old source leaked");
                    test.timedOutRequest = test.latest("disk:/other");
                    test.check(test.timedOutRequest !== undefined, "new source not sampled");
                    test.timedOutRequest.callback({
                        "state": "timeout"
                    });
                    Monitoring.groups["disk:/other"].next = 0;
                } else if (test.step === 4) {
                    test.check(test.handles[0].reading.state === "unavailable", "timeout did not invalidate value");
                    test.check(test.latest("disk:/other") === test.timedOutRequest, "overlapping timed-out process");
                    test.timedOutRequest.reaped();
                } else if (test.step === 5) {
                    const retry = test.latest("disk:/other");
                    test.check(retry !== test.timedOutRequest, "no retry after process exit");
                    retry.finish(test.diskResult("/other", Date.now() - 3000, 25));
                } else if (test.step === 6) {
                    test.check(test.handles[0].reading.state === "unavailable", "stale measurement displayed as current");
                    Monitoring.groups["disk:/other"].next = 0;
                } else if (test.step === 7) {
                    test.latest("disk:/other").finish(test.diskResult("/other", Date.now(), 50));
                } else if (test.step === 8) {
                    test.check(test.handles[0].reading.state === "available" && test.handles[0].reading.value === 50, "fresh sample did not recover");
                    Monitoring.lastTick = Date.now() + 10000;
                    Monitoring.tick();
                    test.check(test.handles[0].reading.state === "unavailable", "clock correction left a current reading");
                    Monitoring.releaseOwner(owner);
                } else {
                    test.check(Monitoring.handles.length === 0, "abandoned handle");
                    test.check(Object.keys(Monitoring.groups).length === 0, "abandoned collection");
                    timer.stop();
                    test.complete(true, "");
                }
                test.step++;
            } catch (error) {
                timer.stop();
                test.complete(false, String(error));
            }
        }
    }

}
