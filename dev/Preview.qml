pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import "../package/contents/ui" as Horizon
import "../package/contents/ui/lib/Preferences.js" as Preferences
import "../package/contents/ui/lib/Simulation.js" as Simulation

Controls.ApplicationWindow {
    id: window
    function option(key, fallback) {
        const index = Qt.application.arguments.indexOf(key);
        return index >= 0 ? Qt.application.arguments[index + 1] : fallback;
    }
    readonly property string capture: option("--capture", "")
    readonly property int profileSeconds: Number(option("--profile", 0))
    readonly property int barHeight: capture || profileSeconds ? 0 : 70
    property int presetCount: Number(option("--count", 2))
    property int presetScenario: Number(option("--scenario", 0))
    property bool darkPalette: Qt.application.arguments.includes("--dark")
    property bool paused: !!capture
    property string manualControls: "{}"
    property int paintCount: 0
    property real paintTotal: 0
    property real slowestPaint: 0

    width: Number(option("--width", 720))
    height: Number(option("--height", 340)) + barHeight
    minimumWidth: 240
    minimumHeight: 120 + barHeight
    title: qsTr("Horizon · Simulation Preview")
    visible: true

    Horizon.GraphStyle {
        id: appearance
        foreground: window.darkPalette ? "#e3e6e9" : "#212323"
        background: window.darkPalette ? "#1b1e22" : "#f7f7f4"
        smooth: Qt.application.arguments.includes("--smooth")
    }

    Horizon.SimulatedGpuProvider {
        id: simulationSource
        gpuCount: window.presetCount
        scenario: window.presetScenario
        paused: window.paused
        manualControls: window.manualControls
    }
    Horizon.GpuStore {
        id: history
        provider: simulationSource
        keepTime: !window.paused
    }
    Horizon.HorizonWidget {
        id: widget
        anchors.fill: parent
        anchors.bottomMargin: window.barHeight
        style: appearance
        store: history
        simulation: true
        freeze: window.paused
        onGraphRendered: elapsed => {
            if (window.profileSeconds) {
                ++window.paintCount;
                window.paintTotal += elapsed;
                window.slowestPaint = Math.max(window.slowestPaint, elapsed);
            }
        }
    }

    function seed() {
        const end = Date.now();
        history.resetClock(end - history.historyMs);
        simulationSource.seed(history.historyMs, end);
    }

    Component.onCompleted: {
        if (presetScenario !== 14 && !Qt.application.arguments.includes("--cold"))
            seed();
    }

    Timer {
        running: !!window.capture
        interval: 450
        onTriggered: widget.grabToImage(result => {
            if (!result.saveToFile(window.capture))
                console.error("Could not save the preview to " + window.capture);
            Qt.quit();
        })
    }
    Timer {
        running: window.profileSeconds > 0
        interval: window.profileSeconds * 1000
        onTriggered: {
            const average = window.paintTotal / Math.max(1, window.paintCount);
            console.info("Canvas paint count " + window.paintCount + ", mean " + average.toFixed(2)
                        + " ms, max " + window.slowestPaint + " ms");
            Qt.quit();
        }
    }

    ColumnLayout {
        visible: window.barHeight > 0
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 5
        height: window.barHeight - 10
        RowLayout {
            Controls.ComboBox {
                Layout.fillWidth: true
                model: Preferences.scenarios
                currentIndex: window.presetScenario
                onActivated: index => window.presetScenario = index
                Accessible.name: qsTr("Scenario")
            }
            Controls.SpinBox {
                from: 0
                to: 32
                value: window.presetCount
                onValueModified: window.presetCount = value
                Accessible.name: qsTr("GPU count")
            }
            Controls.CheckBox {
                text: qsTr("Dark")
                checked: window.darkPalette
                onToggled: window.darkPalette = checked
            }
        }
        RowLayout {
            Controls.Button {
                text: window.paused ? qsTr("Resume") : qsTr("Pause")
                onClicked: window.paused = !window.paused
            }
            Controls.Button {
                text: qsTr("Step")
                onClicked: simulationSource.step()
            }
            Controls.Button {
                text: qsTr("Seed")
                onClicked: window.seed()
            }
            Controls.Button {
                text: qsTr("Manual…")
                onClicked: manualDialog.open()
            }
            Item { Layout.fillWidth: true }
        }
    }
    Controls.Dialog {
        id: manualDialog
        title: qsTr("Simulated telemetry")
        modal: true
        anchors.centerIn: parent
        width: Math.min(440, parent.width - 16)
        height: Math.min(420, parent.height - 16)
        standardButtons: Controls.Dialog.Close
        function update(key, field, value) {
            const copy = Preferences.decode(window.manualControls);
            const entry = copy[key] ?? {};
            entry[field] = value;
            copy[key] = entry;
            window.manualControls = JSON.stringify(copy);
        }
        Controls.ScrollView {
            anchors.fill: parent
            contentWidth: availableWidth
            ColumnLayout {
                width: parent.width
                Repeater {
                    model: Simulation.describe(window.presetCount, window.presetScenario, 8)
                    RowLayout {
                        id: settingsRow
                        required property var modelData
                        readonly property var values: simulationSource.controls[modelData.id] ?? {}
                        Layout.fillWidth: true
                        Controls.Label {
                            text: settingsRow.modelData.name
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Controls.SpinBox {
                            enabled: window.presetScenario === 15
                            from: 0
                            to: 100
                            value: settingsRow.values.utilization ?? 50
                            onValueModified: manualDialog.update(settingsRow.modelData.id, "utilization", value)
                        }
                        Controls.ComboBox {
                            model: [qsTr("Scenario"), qsTr("Unavailable"), qsTr("Silent")]
                            currentIndex: settingsRow.values.state ?? 0
                            onActivated: index => manualDialog.update(settingsRow.modelData.id, "state", index)
                        }
                    }
                }
            }
        }
    }
}
