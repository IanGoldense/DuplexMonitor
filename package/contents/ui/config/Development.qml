pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import "../lib/Preferences.js" as Preferences
import "../lib/Simulation.js" as Simulation

KCM.SimpleKCM {
    id: page
    property bool cfg_simulation: false
    property int cfg_simulationCount: 2
    property int cfg_scenario: 0
    property string cfg_simulationControls: "{}"
    readonly property var overrides: Preferences.decode(cfg_simulationControls)

    function update(device, key, value) {
        const copy = Preferences.decode(cfg_simulationControls);
        const controls = copy[device] ?? {};
        controls[key] = value;
        copy[device] = controls;
        cfg_simulationControls = JSON.stringify(copy);
    }
    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing
        SettingsForm {
            Layout.fillWidth: true
            owner: page
            specs: [
                { key: "simulation", label: qsTr("Use simulation"), kind: "bool" },
                { key: "simulationCount", label: qsTr("Simulated GPUs"), min: 0, max: 32, toggle: "simulation", disableWhen: false },
                { key: "scenario", label: qsTr("Scenario"), choices: Preferences.scenarios, toggle: "simulation", disableWhen: false }
            ]
        }
        Repeater {
            model: page.cfg_simulation ? Simulation.describe(page.cfg_simulationCount, page.cfg_scenario, 8) : []
            Controls.GroupBox {
                id: gpu
                required property var modelData
                title: modelData.name
                Layout.fillWidth: true
                readonly property var controls: page.overrides[modelData.id] ?? {}
                Kirigami.FormLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    Field {
                        Kirigami.FormData.label: qsTr("Manual utilization (%)")
                        spec: { return { min: 0, max: 100 }; }
                        setting: gpu.controls.utilization ?? 50
                        enabled: page.cfg_scenario === 15
                        onEdited: next => page.update(gpu.modelData.id, "utilization", next)
                    }
                    Field {
                        Kirigami.FormData.label: qsTr("Telemetry")
                        spec: { return { choices: [qsTr("Follow scenario"), qsTr("Unavailable"), qsTr("Stop sending")] }; }
                        setting: gpu.controls.state ?? 0
                        onEdited: next => page.update(gpu.modelData.id, "state", next)
                    }
                }
            }
        }
    }
}
