pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import ".." as Horizon
import "../lib/Preferences.js" as Preferences
import "../lib/Simulation.js" as Simulation

KCM.SimpleKCM {
    id: page
    property string cfg_gpuAppearance: "{}"
    property bool cfg_swap: false
    property var settings: Plasmoid.configuration
    readonly property bool simulation: settings.simulation
    readonly property var devices: simulation ? Simulation.describe(settings.simulationCount, settings.scenario, 8)
                                               : (source.item as Horizon.TelemetryProvider)?.devices ?? []
    readonly property var overrides: Preferences.decode(cfg_gpuAppearance)

    function update(device, key, value) {
        const copy = Preferences.decode(cfg_gpuAppearance);
        const properties = copy[device] ?? {};
        properties[key] = value;
        copy[device] = properties;
        cfg_gpuAppearance = JSON.stringify(copy);
    }
    function restore(device) {
        const copy = Preferences.decode(cfg_gpuAppearance);
        delete copy[device];
        cfg_gpuAppearance = JSON.stringify(copy);
    }

    Dialogs.ColorDialog {
        id: colorDialog
        objectName: "graphColorDialog"
        title: qsTr("Choose graph color")
        property string deviceId
        onAccepted: page.update(deviceId, "color", selectedColor.toString())
    }
    Loader {
        id: source
        active: !page.simulation
        sourceComponent: Horizon.SystemGpuProvider { monitor: false }
    }
    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing
        Controls.CheckBox {
            visible: page.devices.length === 2 || page.cfg_swap
            text: qsTr("Swap upper and lower horizons when two GPUs are present")
            checked: page.cfg_swap
            onToggled: page.cfg_swap = checked
        }
        Controls.Label {
            visible: page.devices.length === 0
            text: qsTr("No GPUs exposed.")
        }
        Repeater {
            model: page.devices
            Controls.GroupBox {
                id: gpu
                required property var modelData
                Layout.fillWidth: true
                title: modelData.name
                readonly property var custom: page.overrides[modelData.id] ?? {}
                ColumnLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    Controls.Label {
                        Layout.fillWidth: true
                        text: gpu.modelData.id
                        elide: Text.ElideMiddle
                        opacity: 0.7
                    }
                    Kirigami.FormLayout {
                        Layout.fillWidth: true
                        Field {
                            Kirigami.FormData.label: qsTr("Display name")
                            spec: { return { kind: "text", placeholder: gpu.modelData.name }; }
                            setting: gpu.custom.name ?? ""
                            onEdited: next => page.update(gpu.modelData.id, "name", next)
                        }
                        Field {
                            Kirigami.FormData.label: qsTr("Horizon")
                            spec: { return { choices: [qsTr("Automatic"), qsTr("Upper"), qsTr("Lower")] }; }
                            setting: (gpu.custom.horizon ?? -1) + 1
                            onEdited: next => page.update(gpu.modelData.id, "horizon", next - 1)
                        }
                        RowLayout {
                            Kirigami.FormData.label: qsTr("Graph color")
                            Field {
                                objectName: "graphColor:" + gpu.modelData.id
                                spec: ({ kind: "text", color: true, limit: 7, placeholder: qsTr("Automatic") })
                                setting: gpu.custom.color ?? ""
                                onEdited: next => page.update(gpu.modelData.id, "color", next)
                            }
                            Controls.Button {
                                objectName: "chooseGraphColor:" + gpu.modelData.id
                                text: qsTr("Choose…")
                                Accessible.name: qsTr("Choose graph color for %1").arg(gpu.modelData.name)
                                onClicked: {
                                    colorDialog.deviceId = gpu.modelData.id;
                                    colorDialog.selectedColor = Preferences.color(gpu.custom.color)
                                                              ? Qt.color(gpu.custom.color) : page.Kirigami.Theme.highlightColor;
                                    colorDialog.open();
                                }
                            }
                        }
                        Field {
                            Kirigami.FormData.label: qsTr("Outline")
                            spec: { return { choices: [qsTr("Automatic")].concat(Preferences.outlines) }; }
                            setting: (gpu.custom.outline ?? -1) + 1
                            onEdited: next => page.update(gpu.modelData.id, "outline", next - 1)
                        }
                        Field {
                            Kirigami.FormData.label: qsTr("Fill opacity multiplier (%)")
                            spec: { return { min: 0, max: 100, step: 5 }; }
                            setting: gpu.custom.opacity ?? 100
                            onEdited: next => page.update(gpu.modelData.id, "opacity", next)
                        }
                        Controls.Button {
                            text: qsTr("Restore automatic appearance")
                            enabled: Object.keys(gpu.custom).length > 0
                            onClicked: page.restore(gpu.modelData.id)
                        }
                    }
                }
            }
        }
    }
}
