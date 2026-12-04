import QtQuick
import "lib/Simulation.js" as Simulation
import "lib/Preferences.js" as Preferences

TelemetryProvider {
    id: root
    property int gpuCount: 2
    property int scenario: 0
    property string manualControls: "{}"
    property bool paused: false
    property int tick: -1
    property bool started: false
    readonly property var controls: Preferences.decode(manualControls)

    Component.onCompleted: {
        root.started = true;
        root.refreshDevices();
        root.initialized = true;
        if (!root.paused)
            Qt.callLater(root.step);
    }
    onGpuCountChanged: if (started) refreshDevices()
    onScenarioChanged: if (started) refreshDevices()

    Timer {
        interval: root.samplingMs
        repeat: true
        running: !root.paused
        onTriggered: root.step()
    }

    function refreshDevices() {
        const next = Simulation.describe(root.gpuCount, root.scenario, root.tick);
        if (JSON.stringify(next) !== JSON.stringify(root.devices))
            root.devices = next;
    }

    function step() {
        ++root.tick;
        root.refreshDevices();
        root.reported(Date.now(), Simulation.packet(root.devices, root.scenario, root.tick,
                                                      root.samplingMs, root.controls));
    }

    function seed(duration, end) {
        // Development harness only. The installed widget accumulates data from startup.
        const steps = Math.floor(duration / root.samplingMs);
        for (let index = -steps; index <= 0; ++index) {
            root.tick = index + steps;
            root.refreshDevices();
            root.reported(end + index * root.samplingMs,
                          Simulation.packet(root.devices, root.scenario, root.tick,
                                            root.samplingMs, root.controls));
        }
    }
}
