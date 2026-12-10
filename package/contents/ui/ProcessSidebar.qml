pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.ksysguard.process as Process

Item {
    id: root
    required property GpuStore store
    required property GraphStyle style
    required property var enabledMetrics
    signal metricsEdited(var metrics)
    readonly property var metrics: [
        { attribute: "usage", label: qsTr("CPU"), empty: qsTr("No CPU activity reported") },
        { attribute: "vmRSS", label: qsTr("RAM"), empty: qsTr("No memory usage reported") },
        { attribute: "gpu_usage", label: qsTr("GPU"), empty: qsTr("No GPU activity reported") }
    ].filter(metric => processes.availableAttributes.includes(metric.attribute))
    readonly property var selectedMetrics: metrics.filter(metric => enabledMetrics?.includes(metric.attribute))
    readonly property bool observing: visible && root.Window.window?.visible === true && selectedMetrics.length > 0
    property var rankings: ({})
    property bool hasProcesses: false

    onSelectedMetricsChanged: Qt.callLater(root.refresh)
    onVisibleChanged: if (!visible) metricPopup?.close()

    function gpuModelName(name) {
        // The PCI database can wrap the model name in brackets after the chipset name.
        const model = name.trim().match(/\[([^\]]+)\]$/)?.[1] ?? name;
        return model.trim().replace(/^(amd|intel|nvidia)\s+/i, "").toLowerCase();
    }

    function gpuForName(name) {
        if (typeof name !== "string")
            return null;
        const model = gpuModelName(name);
        // The process model's numbered fallback uses the DRM minor, not the graph slot.
        if (!model || /^gpu\s*\d*$/.test(model))
            return null;
        const matches = store.devices.filter(device => device.removedAt < 0 && gpuModelName(device.systemName) === model);
        const device = matches.length === 1 ? matches[0] : null;
        return device?.sensor && device.appearance?.color ? device : null;
    }

    function valueAt(row, column) {
        return column < 0 ? undefined : processes.data(processes.index(row, column), Process.ProcessDataModel.Value);
    }

    function refresh() {
        if (!observing)
            return;
        const count = processes.rowCount();
        const attributes = processes.enabledAttributes;
        const gpuNameColumn = attributes.indexOf("gpu_module");
        const gpuUsageColumn = attributes.indexOf("gpu_usage");
        const gpuMemoryColumn = attributes.indexOf("gpu_memory");
        const next = {};
        for (let index = 0; index < selectedMetrics.length; ++index) {
            const attribute = selectedMetrics[index].attribute;
            const column = index + 2;
            const limit = attribute === "vmRSS"
                ? processes.headerData(column, Qt.Horizontal, Process.ProcessDataModel.Maximum) : 100;
            const ranking = [];
            for (let row = 0; row < count; ++row) {
                const value = valueAt(row, column);
                if (typeof value === "number" && Number.isFinite(value) && value > 0)
                    ranking.push({ row: row, value: value });
            }
            ranking.sort((a, b) => b.value - a.value || a.row - b.row);
            next[attribute] = ranking.slice(0, 8).map(entry => ({
                name: valueAt(entry.row, 0),
                pid: valueAt(entry.row, 1),
                usage: processes.data(processes.index(entry.row, column), Process.ProcessDataModel.FormattedValue),
                share: Number.isFinite(limit) && limit > 0 ? entry.value / limit : null,
                // KDE may retain a GPU name after the process stops using it.
                gpuName: gpuNameColumn >= 0 && (valueAt(entry.row, gpuUsageColumn) > 0 || valueAt(entry.row, gpuMemoryColumn) > 0)
                    ? valueAt(entry.row, gpuNameColumn) : ""
            }));
        }
        rankings = next;
        hasProcesses = count > 0;
    }

    Process.ProcessDataModel {
        id: processes
        enabled: root.observing
        flatList: true
        enabledAttributes: {
            const attributes = ["name", "pid"].concat(root.selectedMetrics.map(metric => metric.attribute));
            if (processes.availableAttributes.includes("gpu_module")) {
                for (const attribute of ["gpu_module", "gpu_usage", "gpu_memory"]) {
                    if (processes.availableAttributes.includes(attribute) && !attributes.includes(attribute))
                        attributes.push(attribute);
                }
            }
            return attributes;
        }
    }
    Timer {
        interval: 2000
        running: root.observing
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
    Rectangle {
        width: 1
        height: parent.height
        color: root.style.foreground
        opacity: 0.35
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 9
        spacing: 4
        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: qsTr("Processes")
                elide: Text.ElideRight
                font.family: root.style.fontFamily
                font.pixelSize: root.style.labelSize
                font.bold: true
                color: root.style.foreground
            }
            Controls.Button {
                id: metricPicker
                objectName: "processMetric"
                Layout.maximumWidth: root.width * 0.6
                text: qsTr("Resources") + " ▾"
                down: pressed || metricPopup.opened
                onClicked: metricPopup.visible ? metricPopup.close() : metricPopup.open()

                Controls.Popup {
                    id: metricPopup
                    objectName: "processMetricPopup"
                    x: metricPicker.width - width
                    y: metricPicker.height + 2
                    width: Math.max(metricPicker.width, implicitWidth)
                    focus: true
                    closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutsideParent
                    onOpened: metricOptions.itemAt(0)?.forceActiveFocus()

                    contentItem: ColumnLayout {
                        spacing: 0
                        Repeater {
                            id: metricOptions
                            model: root.metrics
                            Controls.CheckBox {
                                required property var modelData
                                objectName: "processMetric:" + modelData.attribute
                                Layout.fillWidth: true
                                text: modelData.label
                                checked: root.enabledMetrics?.includes(modelData.attribute) ?? false
                                onToggled: {
                                    const attributes = Array.from(root.enabledMetrics ?? []);
                                    root.metricsEdited(checked ? attributes.concat(modelData.attribute)
                                                               : attributes.filter(attribute => attribute !== modelData.attribute));
                                }
                            }
                        }
                    }
                }
            }
        }
        Flickable {
            id: list
            objectName: "processList"
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.selectedMetrics.length > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            contentWidth: width
            contentHeight: sections.height
            interactive: contentHeight > height
            Controls.ScrollBar.vertical: Controls.ScrollBar {
                policy: list.contentHeight > list.height ? Controls.ScrollBar.AlwaysOn
                                                         : Controls.ScrollBar.AlwaysOff
                width: 8
            }
            Column {
                id: sections
                width: list.width - (list.contentHeight > list.height ? 9 : 0)
                spacing: 7
                Repeater {
                    model: root.selectedMetrics
                    Column {
                        id: section
                        required property var modelData
                        readonly property var entries: root.rankings[modelData.attribute] ?? []
                        objectName: "processSection:" + modelData.attribute
                        width: sections.width
                        Text {
                            text: section.modelData.label
                            height: implicitHeight + 2
                            font.family: root.style.fontFamily
                            font.pixelSize: root.style.labelSize
                            font.bold: true
                            color: root.style.foreground
                        }
                        Repeater {
                            model: section.entries.length
                            ProcessRow {
                                required property int index
                                objectName: "processRow:" + index
                                width: section.width
                                process: section.entries[index]
                                metric: section.modelData
                            }
                        }
                        Text {
                            visible: section.entries.length === 0
                            width: section.width
                            text: root.hasProcesses ? section.modelData.empty : qsTr("Collecting process data…")
                            wrapMode: Text.WordWrap
                            font.family: root.style.fontFamily
                            font.pixelSize: root.style.labelSize
                            color: root.style.foreground
                            opacity: 0.75
                        }
                    }
                }
            }
        }
        Text {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.selectedMetrics.length === 0
            text: qsTr("Select resources to show processes")
            wrapMode: Text.WordWrap
            font.family: root.style.fontFamily
            font.pixelSize: root.style.labelSize
            color: root.style.foreground
            opacity: 0.75
        }
    }

    component ProcessRow: Item {
        id: entry
        required property var process
        required property var metric
        readonly property GpuState gpu: root.gpuForName(process?.gpuName)
        readonly property color ink: gpu ? Qt.color(gpu.appearance.color) : root.style.foreground
        readonly property string ramShareText: metric.attribute === "vmRSS" && process?.share != null
            ? qsTr("%1% of system RAM").arg((process.share * 100).toLocaleString(Qt.locale(), "f", 2)) : ""
        readonly property string details: [ramShareText, gpu ? qsTr("GPU: %1").arg(gpu.displayName) : ""].filter(Boolean).join("\n")
        height: Math.max(20, root.style.labelSize + 8)
        Accessible.role: Accessible.StaticText
        Accessible.name: qsTr("%1, PID %2, %3 %4")
            .arg(process?.name ?? "").arg(process?.pid ?? "").arg(metric.label).arg(process?.usage ?? "")
        Accessible.description: details
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 1
            anchors.bottomMargin: 1
            visible: entry.process?.share != null
            radius: 3
            color: Qt.alpha(entry.ink, entry.gpu ? 0.12 : 0.06)
            Rectangle {
                objectName: "processUsageBar"
                anchors.left: parent.left
                width: entry.process?.share > 0
                    ? Math.min(parent.width, Math.max(1, parent.width * entry.process.share)) : 0
                height: parent.height
                radius: parent.radius
                color: Qt.alpha(entry.ink, entry.gpu ? 0.30 : 0.20)
            }
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 5
            anchors.rightMargin: 5
            Text {
                Layout.fillWidth: true
                text: entry.process?.name ?? ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: root.style.fontFamily
                font.pixelSize: root.style.labelSize
                color: root.style.foreground
            }
            Text {
                text: entry.process?.usage ?? ""
                font.family: root.style.fontFamily
                font.pixelSize: root.style.labelSize
                color: root.style.foreground
            }
        }
        HoverHandler { id: hover }
        Controls.ToolTip.visible: hover.hovered
        Controls.ToolTip.delay: root.style.supplementary && !root.style.reduced ? 350 : 0
        Controls.ToolTip.text: qsTr("%1 (PID %2)").arg(entry.process?.name ?? "").arg(entry.process?.pid ?? "")
            + (entry.details ? "\n" + entry.details : "")
    }
}
