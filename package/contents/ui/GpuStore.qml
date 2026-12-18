import QtQuick
import "lib/History.js" as History
import "lib/Preferences.js" as Preferences

Item {
    id: root
    visible: false
    property TelemetryProvider provider
    property bool keepTime: true
    property int historyMs: 60000
    property int samplingMs: 1000
    property int staleMs: 0
    property string customizations: "{}"
    property bool swap: false
    property var devices: []
    property var byId: Object.create(null)
    property var assignments: ({})
    property double now: Date.now()
    readonly property bool initialized: provider?.initialized ?? false
    signal frame()

    Component {
        id: gpuState
        GpuState {}
    }

    Connections {
        target: root.provider
        function onDevicesChanged() { root.reconcile(root.provider.devices, Date.now()); }
        function onReported(timestamp, readings) { root.ingest(timestamp, readings); }
    }
    Timer {
        interval: Math.min(1000, root.samplingMs)
        repeat: true
        running: root.keepTime && !!root.provider
        onTriggered: root.advance(Date.now())
    }
    onProviderChanged: {
        for (const device of root.devices)
            device.destroy();
        root.byId = Object.create(null);
        root.assignments = {};
        root.devices = [];
        root.now = Date.now();
        root.reconcile(root.provider?.devices ?? [], root.now);
    }
    onCustomizationsChanged: updateAppearance()
    onSwapChanged: updateAppearance()
    onHistoryMsChanged: advance(root.now)

    function updateAppearance() {
        const overrides = Preferences.decode(root.customizations);
        const swapped = root.swap && root.devices.filter(entry => entry.removedAt < 0).length === 2;
        for (const entry of root.devices)
            entry.appearance = Preferences.appearance(entry.deviceId, root.assignments[entry.deviceId], overrides, swapped);
        root.frame();
    }

    function reconcile(descriptors, timestamp) {
        root.assignments = Preferences.assign(descriptors, root.assignments);
        const present = new Set();
        let changed = false;
        const list = root.devices.slice();
        for (const descriptor of descriptors) {
            present.add(descriptor.id);
            let entry = root.byId[descriptor.id];
            if (!entry) {
                entry = gpuState.createObject(root, {
                    deviceId: descriptor.id, sensor: descriptor.sensor,
                    kind: descriptor.kind || "", systemName: descriptor.name, waitingSince: timestamp
                });
                root.byId[descriptor.id] = entry;
                list.push(entry);
                changed = true;
            }
            entry.systemName = descriptor.name;
            if (entry.sensor !== descriptor.sensor || entry.removedAt >= 0) {
                History.append(entry.history, timestamp, null, 0);
                entry.sensor = descriptor.sensor;
                entry.status = entry.sensor ? "waiting" : "unsupported";
                entry.waitingSince = timestamp;
                entry.lastReport = -1;
                entry.lastValid = -1;
                entry.value = NaN;
                entry.removedAt = -1;
            }
        }
        for (const entry of list) {
            if (present.has(entry.deviceId) || entry.removedAt >= 0)
                continue;
            History.append(entry.history, timestamp, null, 0);
            entry.status = "removed";
            entry.removedAt = timestamp;
        }
        if (changed) {
            list.sort((a, b) => root.assignments[a.deviceId].slot - root.assignments[b.deviceId].slot);
            root.devices = list;
        }
        root.updateAppearance();
    }

    function timeout(entry) {
        return root.staleMs || Math.max(root.provider?.minimumStaleMs ?? 0,
                                        3 * Math.max(root.samplingMs, entry.cadence));
    }

    function resetClock(timestamp) {
        // Date.now is the same clock used by both providers. A backward wall-clock
        // adjustment invalidates the ordering of existing receipt timestamps.
        for (const entry of root.devices) {
            entry.history = [];
            entry.lastReport = -1;
            entry.lastValid = -1;
            entry.waitingSince = timestamp;
            if (entry.removedAt >= 0)
                entry.removedAt = timestamp;
            else
                entry.status = entry.sensor ? "waiting" : "unsupported";
        }
        root.now = timestamp;
    }

    function ingest(timestamp, readings) {
        if (timestamp < root.now - 150)
            root.resetClock(timestamp);
        for (const reading of readings) {
            const entry = root.byId[reading.id];
            if (!entry || entry.removedAt >= 0 || !entry.sensor)
                continue;
            const valid = History.valid(reading.value);
            const timeout = root.timeout(entry);
            entry.cadence = Math.max(1, reading.cadence || root.samplingMs);
            if (entry.lastReport >= 0 && timestamp - entry.lastReport > timeout)
                History.append(entry.history, entry.lastReport + timeout, null, 0);
            if (!History.append(entry.history, timestamp, valid ? reading.value : null, root.timeout(entry))
                    && valid)
                continue;
            entry.lastReport = timestamp;
            entry.status = valid ? "live" : "unavailable";
            if (valid) {
                entry.value = reading.value;
                entry.lastValid = timestamp;
            }
        }
        root.advance(Math.max(timestamp, root.now));
    }

    function advance(timestamp) {
        if (timestamp < root.now)
            root.resetClock(timestamp);
        root.now = timestamp;
        let expired = false;
        for (const entry of root.devices) {
            if ((entry.status === "live" || (entry.status === "unavailable" && entry.lastReport >= 0))
                    && timestamp - entry.lastReport > root.timeout(entry)) {
                History.append(entry.history, entry.lastReport + root.timeout(entry), null, 0);
                entry.status = "stale";
            } else if (entry.status === "waiting" && timestamp - entry.waitingSince > root.timeout(entry)) {
                entry.status = "unavailable";
            }
            History.prune(entry.history, timestamp - root.historyMs);
            if (entry.removedAt >= 0 && !entry.history.some(sample => sample.value !== null)
                    && timestamp - entry.removedAt >= 3000) {
                delete root.byId[entry.deviceId];
                delete root.assignments[entry.deviceId];
                entry.destroy();
                expired = true;
            }
        }
        if (expired)
            root.devices = root.devices.filter(entry => !!root.byId[entry.deviceId]);
        root.frame();
    }
}
