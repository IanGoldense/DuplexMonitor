import QtQuick
import org.kde.ksysguard.sensors as Sensors
import "lib/Discovery.js" as Discovery

TelemetryProvider {
    id: root
    // Some GPU drivers report more slowly than KDE's advertised sensor cadence.
    // Allow normal reports up to two seconds apart, with room for timer jitter.
    minimumStaleMs: 3000
    property bool monitor: true
    property var subscriptions: Object.create(null)
    property var pending: Object.create(null)

    Sensors.SensorTreeModel {
        id: tree
        onRowsInserted: scanTimer.restart()
        onRowsRemoved: scanTimer.restart()
        onModelReset: scanTimer.restart()
        onDataChanged: scanTimer.restart()
    }

    Timer {
        id: scanTimer
        interval: 120
        onTriggered: root.scan()
    }
    Timer {
        interval: 3000
        running: true
        onTriggered: {
            root.scan();
            root.initialized = true;
        }
    }
    Component {
        id: reader
        NativeReading {}
    }

    function collectGpuLeaves(leaves, parentIndex) {
        const count = parentIndex === undefined ? tree.rowCount() : tree.rowCount(parentIndex);
        for (let row = 0; row < count; ++row) {
            const index = parentIndex === undefined ? tree.index(row, 0) : tree.index(row, 0, parentIndex);
            if (tree.hasChildren(index)) {
                root.collectGpuLeaves(leaves, index);
                continue;
            }
            const path = tree.data(index, Sensors.SensorTreeModel.SensorId);
            if (typeof path === "string" && path.startsWith("gpu/"))
                leaves.push({ id: path, label: String(tree.data(index, Qt.DisplayRole) || "") });
        }
    }

    function scan() {
        const leaves = [];
        root.collectGpuLeaves(leaves);
        const old = root.subscriptions;
        const previous = Object.create(null);
        for (const [path, subscription] of Object.entries(old))
            previous[path] = subscription.descriptor;
        const next = Discovery.devicesFromLeaves(leaves, previous);
        const subscriptions = Object.create(null);
        const nextByPath = Object.create(null);
        for (const device of next)
            nextByPath[device.path] = device;
        for (const [path, subscription] of Object.entries(old)) {
            const device = nextByPath[path];
            if (!device || device.id !== subscription.descriptor.id
                    || device.sensor !== subscription.descriptor.sensor
                    || device.nameSensor !== subscription.descriptor.nameSensor) {
                root.unsubscribe(subscription);
                delete old[path];
            }
        }
        for (const device of next) {
            const subscription = old[device.path] ?? root.subscribe(device);
            subscriptions[device.path] = subscription;
            device.name = subscription.name || device.name;
            subscription.descriptor = device;
        }
        root.subscriptions = subscriptions;
        root.publishDevices();
        if (tree.rowCount() > 0)
            root.initialized = true;
    }

    function publishDevices() {
        const devices = Object.values(root.subscriptions).map(entry =>
            Object.assign({}, entry.descriptor, { name: entry.name || entry.descriptor.name }));
        root.devices = devices;
    }

    function subscribe(device) {
        const entry = { descriptor: device, usage: null, nameReader: null, name: "", lastAccepted: -1 };
        if (root.monitor && device.sensor) {
            entry.usage = reader.createObject(root, { path: device.sensor });
            entry.usage.interrupted.connect(() => {
                if (root.subscriptions[device.path] !== entry)
                    return;
                delete root.pending[device.id];
                entry.lastAccepted = -1;
                root.reported(Date.now(), [{ id: device.id, value: null, cadence: root.samplingMs }]);
            });
            entry.usage.received.connect((value, interval) => {
                if (root.subscriptions[device.path] !== entry)
                    return;
                const now = Date.now();
                // Allow timer jitter when the requested period matches a service tick.
                if (entry.lastAccepted >= 0 && now >= entry.lastAccepted
                        && now - entry.lastAccepted < root.samplingMs - 35)
                    return;
                entry.lastAccepted = now;
                root.pending[device.id] = { id: device.id, value: value, cadence: interval };
                Qt.callLater(root.flush);
            });
        }
        if (root.monitor && device.nameSensor) {
            entry.nameReader = reader.createObject(root, { path: device.nameSensor });
            entry.nameReader.received.connect(value => {
                if (root.subscriptions[device.path] !== entry || typeof value !== "string" || !value.trim())
                    return;
                entry.name = value;
                root.publishDevices();
                entry.nameReader.stop();
                entry.nameReader.destroy();
                entry.nameReader = null;
            });
        }
        return entry;
    }

    function unsubscribe(entry) {
        for (const model of [entry.usage, entry.nameReader]) {
            if (model) {
                model.stop();
                model.destroy();
            }
        }
        delete root.pending[entry.descriptor.id];
    }

    function flush() {
        const readings = Object.values(root.pending);
        root.pending = Object.create(null);
        if (readings.length)
            root.reported(Date.now(), readings);
    }

    Component.onCompleted: scanTimer.start()
    Component.onDestruction: {
        // SensorDataModel requires an explicit unsubscribe before destruction.
        for (const entry of Object.values(root.subscriptions)) {
            entry.usage?.stop();
            entry.nameReader?.stop();
        }
    }
}
