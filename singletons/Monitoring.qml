import QtQuick
import Quickshell
pragma Singleton

// Single owner of live measurement subscriptions. Go collects and interprets readings.
Singleton {
    id: root

    property var handles: []
    property var waiters: []
    property var groups: ({})
    property var catalogs: ({})
    property double lastTick: 0
    // Testable private transport; modules always reach this singleton through ModuleApi.
    property var transport: function(program, args, input, timeout, callback, tag, retain) {
        return Backend.run(program, args, input, timeout, callback, tag, retain);
    }
    readonly property var metrics: ["cpu-load", "cpu-temperature", "cpu-fan", "gpu-load", "gpu-temperature", "gpu-fan", "ram", "swap", "disk"]
    readonly property var domains: ["cpu-sensors", "gpus", "mounts"]

    Component {
        id: subscription
        QtObject {
            id: handle
            property var owner
            property string metric
            property var selection
            property int intervalSeconds
            property var snapshot
            readonly property var reading: snapshot
            property string key: ""
            property bool active: true
            property string warning: ""
            property var resolvedCatalog: null
            property var resolvedSource: null
            property var lastPublished: null

            function update(selection, intervalSeconds) {
                if (!active || !root.valid(metric, selection, intervalSeconds))
                    return false;
                const next = root.normalized(metric, selection);
                if (JSON.stringify(next) !== JSON.stringify(handle.selection)) {
                    handle.selection = next;
                    key = "";
                    resolvedCatalog = null;
                    resolvedSource = null;
                    lastPublished = null;
                    snapshot = root.state(metric, "pending", "initializing");
                    warning = "";
                }
                handle.intervalSeconds = intervalSeconds;
                root.schedule();
                return true;
            }

            function release() {
                if (!active)
                    return;
                active = false;
                root.handles = root.handles.filter(h => h !== handle);
                root.schedule();
                Qt.callLater(() => handle.destroy());
            }
        }
    }

    function normalized(metric, selection) {
        const out = {};
        if (metric.startsWith("gpu-"))
            out.device = selection.device ?? "auto";
        if (metric.endsWith("-temperature") || metric.endsWith("-fan"))
            out.sensor = selection.sensor ?? "auto";
        if (metric === "disk")
            out.mount = selection.mount ?? "/";
        return out;
    }

    function valid(metric, selection, interval) {
        if (!metrics.includes(metric) || !selection || typeof selection !== "object" || !Number.isInteger(interval) || interval < 1 || interval > 60)
            return false;
        const s = normalized(metric, selection);
        if (s.device !== undefined && (typeof s.device !== "string" || (s.device !== "auto" && !/^gpu:(pci:[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}[.][0-7]|device:[0-9a-f]+|nvidia:GPU-[a-zA-Z0-9-]+)$/.test(s.device))))
            return false;
        if (s.sensor !== undefined && (typeof s.sensor !== "string" || (s.sensor !== "auto" && !/^sensor:(thermal:[0-9a-f]+:temp|[0-9a-f]+:[0-9a-f]+:(temp|fan)[0-9]+)$/.test(s.sensor))))
            return false;
        if (s.mount !== undefined && (typeof s.mount !== "string" || !s.mount.startsWith("/") || s.mount.includes("\0") || (s.mount !== "/" && (s.mount.endsWith("/") || s.mount.split("/").slice(1).some(part => part === "" || part === "." || part === "..")))))
            return false;
        return true;
    }

    function state(metric, status, reason, id) {
        return {metric: metric, sourceId: id ?? "", sourceLabel: id ?? "", state: status, value: null, total: null, observedAtMs: null, reason: reason};
    }

    function subscribe(owner, metric, selection, interval) {
        if (!valid(metric, selection, interval)) {
            owner.log.warn("invalid monitoring subscription for " + metric);
            return null;
        }
        const h = subscription.createObject(root, {
            owner: owner, metric: metric, selection: normalized(metric, selection),
            intervalSeconds: interval, snapshot: state(metric, "pending", "initializing")
        });
        handles = handles.concat([h]);
        schedule();
        return h;
    }

    function sources(owner, requested, callback) {
        if (!Array.isArray(requested) || requested.some(domain => !domains.includes(domain)) || typeof callback !== "function") {
            owner.log.warn("invalid monitoring discovery request");
            return;
        }
        const selected = requested.length ? requested.filter((domain, index) => requested.indexOf(domain) === index) : domains.slice();
        waiters = waiters.concat([{owner: owner, domains: selected, callback: callback, started: Date.now()}]);
        schedule();
    }

    function releaseOwner(owner) {
        for (const h of handles.slice()) {
            if (h.owner === owner)
                h.release();
        }
        waiters = waiters.filter(w => w.owner !== owner);
        schedule();
    }

    function discoveryDomain(metric) {
        if (metric.startsWith("gpu-"))
            return "gpus";
        if (metric === "cpu-temperature" || metric === "cpu-fan")
            return "cpu-sensors";
        if (metric === "disk")
            return "mounts";
        return "";
    }

    function resolve(h) {
        if (h.metric === "cpu-load")
            return {id: "system:cpu", group: "cpu"};
        if (h.metric === "ram" || h.metric === "swap")
            return {id: "system:" + h.metric, group: "memory"};
        if (h.metric === "disk")
            return {id: "mount:" + h.selection.mount, group: "disk:" + h.selection.mount};
        const catalog = catalogs[discoveryDomain(h.metric)];
        if (!catalog) {
            h.resolvedCatalog = null;
            h.resolvedSource = null;
            return null;
        }
        if (h.resolvedCatalog === catalog)
            return h.resolvedSource;
        h.resolvedCatalog = catalog;
        h.resolvedSource = resolveCatalog(h, catalog);
        return h.resolvedSource;
    }

    function resolveCatalog(h, catalog) {
        const gpu = h.metric.startsWith("gpu-");
        const device = gpu ? (h.selection.device === "auto" ? catalog.defaultGpuId : h.selection.device) : "";
        let candidates = catalog.sources.filter(s => s.metrics.includes(h.metric));
        if (gpu && !device)
            return null;
        if (h.selection.sensor && h.selection.sensor !== "auto") {
            return candidates.find(s => s.id === h.selection.sensor && (!gpu || s.deviceId === device || (h.metric === "gpu-fan" && s.association === "shared"))) ?? null;
        }
        candidates = candidates.filter(s => s.readable !== false);
        if (gpu) {
            candidates = candidates.filter(s => s.deviceId === device);
            if (h.metric !== "gpu-load") {
                const native = candidates.filter(s => s.id.startsWith("sensor:"));
                if (native.length)
                    candidates = native;
            }
        } else {
            candidates = candidates.filter(s => s.association === "cpu");
        }
        candidates.sort((a, b) => a.rank - b.rank || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
        return candidates[0] ?? null;
    }

    function publish(h, reading) {
        if (!h.active)
            return;
        if (h.lastPublished === reading)
            return;
        h.lastPublished = reading;
        const old = h.snapshot;
        if (!old || old.state !== reading.state || old.metric !== reading.metric || old.sourceId !== reading.sourceId || old.sourceLabel !== reading.sourceLabel || old.value !== reading.value || old.total !== reading.total || old.unit !== reading.unit || old.observedAtMs !== reading.observedAtMs || old.reason !== reading.reason || old.detail !== reading.detail)
            h.snapshot = Object.freeze(Object.assign({}, reading));
        if (reading.state === "unavailable") {
            const key = h.selection.sensor && h.selection.sensor !== "auto" ? "sensor" : h.selection.device && h.selection.device !== "auto" ? "device" : h.selection.mount !== undefined ? "mount" : "";
            const warning = key ? key + ": " + reading.reason : "";
            if (warning && h.warning !== warning)
                h.owner.log.warn(warning);
            h.warning = warning;
        } else if (reading.state === "available" || reading.state === "disabled") {
            h.warning = "";
        }
    }

    function schedule() {
        Qt.callLater(root.tick);
    }

    function need(demand, key, interval, entry) {
        if (!demand[key])
            demand[key] = {interval: interval, requests: [], domain: ""};
        demand[key].interval = Math.min(demand[key].interval, interval);
        if (entry && !demand[key].requests.some(r => r.metric === entry.metric && r.sourceId === entry.sourceId))
            demand[key].requests.push(entry);
    }

    function retire(g, key) {
        if (g.active) {
            g.active = false;
            g.generation++;
            g.cache = {};
            g.previous = null;
            if (g.request)
                g.request.cancel();
        }
        if (!g.request)
            delete groups[key];
    }

    function tick() {
        const now = Date.now();
        const fastest = handles.reduce((interval, h) => Math.min(interval, h.intervalSeconds), 60);
        const reset = lastTick && (now < lastTick || now - lastTick > fastest * 2000);
        lastTick = now;
        const demand = {};
        const discovery = {};
        for (const h of handles) {
            const domain = discoveryDomain(h.metric);
            if (domain)
                discovery[domain] = Math.min(discovery[domain] ?? 60, h.intervalSeconds);
        }
        for (const w of waiters) {
            for (const domain of w.domains) {
                // Keep every completed domain until the whole discovery request is delivered.
                discovery[domain] = Math.min(discovery[domain] ?? 60, 2);
            }
        }
        for (const domain in discovery) {
            const key = "discover:" + domain;
            need(demand, key, discovery[domain]);
            demand[key].domain = domain;
        }
        for (const h of handles) {
            const s = resolve(h);
            if (!s) {
                const catalog = catalogs[discoveryDomain(h.metric)];
                const explicit = h.selection.sensor && h.selection.sensor !== "auto" ? h.selection.sensor : h.selection.device && h.selection.device !== "auto" ? h.selection.device : "";
                publish(h, state(h.metric, catalog ? "unavailable" : "pending", catalog ? "missing_source" : "initializing", explicit));
                h.key = "";
                continue;
            }
            const key = h.metric + "|" + s.id;
            if (key !== h.key || reset) {
                h.key = key;
                publish(h, state(h.metric, "pending", "initializing", s.id));
            }
            need(demand, s.group, h.intervalSeconds, {metric: h.metric, sourceId: s.id});
            const result = groups[s.group]?.cache[key];
            if (reset) {
                publish(h, state(h.metric, "unavailable", "stale", s.id));
            } else if (result && (result.observedAtMs === null || (now >= result.observedAtMs && now - result.observedAtMs <= h.intervalSeconds * 2000))) {
                publish(h, result);
            } else if (result) {
                publish(h, state(h.metric, "unavailable", "stale", s.id));
            }
        }
        for (const key in groups) {
            if (!demand[key])
                retire(groups[key], key);
        }
        for (const key in demand) {
            const d = demand[key];
            let g = groups[key];
            if (!g) {
                g = {active: true, generation: 0, request: null, cache: {}, previous: null, next: 0, interval: d.interval};
                groups[key] = g;
            }
            if (!g.active || reset) {
                g.active = true;
                g.generation++;
                g.cache = {};
                g.previous = null;
                g.next = 0;
            }
            if (g.interval !== d.interval) {
                if (d.interval < g.interval && g.request) {
                    g.generation++;
                    g.request.cancel();
                    g.next = now;
                }
                g.next = Math.min(g.next, now + d.interval * 1000);
                g.interval = d.interval;
            }
            if (!g.request && (now >= g.next || (!d.domain && d.requests.some(r => !g.cache[r.metric + "|" + r.sourceId]))))
                collect(key, g, d, now);
        }
        for (const w of waiters.slice()) {
            if (w.domains.every(d => catalogs[d] && catalogs[d].time >= w.started)) {
                waiters = waiters.filter(other => other !== w);
                let sources = [];
                for (const domain of w.domains)
                    sources = sources.concat(catalogs[domain].sources);
                if (w.owner.alive)
                    w.callback({state: w.domains.some(d => catalogs[d].failed) ? "failed" : "ok", sources: JSON.parse(JSON.stringify(sources)), defaultGpuId: catalogs.gpus?.defaultGpuId ?? null});
            }
        }
        for (const domain in catalogs) {
            if (!discovery[domain])
                delete catalogs[domain];
        }
    }

    function collect(key, g, d, now) {
        const generation = g.generation;
        const budget = d.interval * 1000;
        g.next = now + budget;
        const input = d.domain ? {protocol: 1, domains: [d.domain]} : {protocol: 1, group: key, requests: d.requests, previous: g.previous, budgetMs: budget};
        const req = transport("monitoring", [d.domain ? "discover" : "sample"], input, budget, done => {
            if (!g.active || generation !== g.generation)
                return;
            if (d.domain) {
                const result = done.state === "ok" ? done.data : null;
                catalogs[d.domain] = {time: Date.now(), sources: result?.sources ?? [], defaultGpuId: result?.defaultGpuId ?? null, failed: !result};
            } else {
                const readings = done.state === "ok" ? done.data?.measurements ?? [] : [];
                g.previous = done.state === "ok" ? done.data?.previous ?? null : null;
                for (const r of d.requests) {
                    const value = readings.find(m => m.metric === r.metric && m.sourceId === r.sourceId);
                    g.cache[r.metric + "|" + r.sourceId] = value ?? state(r.metric, "unavailable", done.state === "timeout" ? "timeout" : "provider_unavailable", r.sourceId);
                }
            }
            if (done.state !== "ok") {
                if (g.failure !== done.state)
                    Log.warn("monitoring " + key + ": " + done.state);
                g.failure = done.state;
            } else {
                g.failure = "";
            }
            schedule();
        }, "monitoring", true);
        g.request = req;
        req.reaped.connect(() => {
            g.request = null;
            if (!g.active)
                delete groups[key];
            schedule();
        });
    }

    Timer {
        interval: 100
        repeat: true
        running: root.handles.length > 0 || root.waiters.length > 0
        onTriggered: root.tick()
    }
}
