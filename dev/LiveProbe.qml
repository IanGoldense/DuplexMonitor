pragma ComponentBehavior: Bound

import QtQuick
import "../package/contents/ui" as Horizon

Item {
    id: probe
    property int batches: 0
    property var lastSeen: ({})
    property var reportCounts: ({})
    property var afterRemoval: ({})
    property int peerBatches: 0
    property bool peerRemoved: false

    Horizon.SystemGpuProvider {
        id: provider
        onReported: (timestamp, readings) => {
            ++probe.batches;
            for (const reading of readings) {
                probe.lastSeen[reading.id] = reading.value;
                if (typeof reading.value !== "number" || reading.value < 0 || reading.value > 100)
                    continue;
                probe.reportCounts[reading.id] = (probe.reportCounts[reading.id] ?? 0) + 1;
                if (probe.peerRemoved)
                    probe.afterRemoval[reading.id] = (probe.afterRemoval[reading.id] ?? 0) + 1;
            }
        }
    }
    Loader {
        id: peer
        sourceComponent: Horizon.SystemGpuProvider {
            onReported: () => ++probe.peerBatches
        }
    }
    Timer {
        running: true
        interval: 3300
        onTriggered: {
            peer.active = false;
            probe.peerRemoved = true;
        }
    }
    Timer {
        running: true
        interval: 8500
        onTriggered: {
            for (const device of provider.devices)
                console.info(device.path + " | " + device.name + " | " + device.sensor + " | "
                            + (probe.reportCounts[device.id] ?? 0) + " valid reports | latest " + JSON.stringify(probe.lastSeen[device.id]));
            console.info("Discovered " + provider.devices.length + " devices; received " + probe.batches + " batches");
            console.info("Second provider received " + probe.peerBatches
                         + " batches before removal; primary continued on "
                         + Object.keys(probe.afterRemoval).length + " devices");
            Qt.exit(probe.peerBatches && Object.keys(probe.afterRemoval).length ? 0 : 2);
        }
    }
}
