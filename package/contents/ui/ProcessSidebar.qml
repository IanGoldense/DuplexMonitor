pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.ksysguard.process as Process

Item {
    id: root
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

    function refresh() {
        if (!observing)
            return;
        const count = processes.rowCount();
        const next = {};
        for (let index = 0; index < selectedMetrics.length; ++index) {
            const attribute = selectedMetrics[index].attribute;
            const column = index + 2;
            const limit = attribute === "vmRSS"
                ? processes.headerData(column, Qt.Horizontal, Process.ProcessDataModel.Maximum) : 100;
            const ranking = [];
            for (let row = 0; row < count; ++row) {
                const value = processes.data(processes.index(row, column), Process.ProcessDataModel.Value);
                if (typeof value === "number" && Number.isFinite(value) && value > 0)
                    ranking.push({ row: row, value: value });
            }
            ranking.sort((a, b) => b.value - a.value || a.row - b.row);
            next[attribute] = ranking.slice(0, 8).map(entry => ({
                name: processes.data(processes.index(entry.row, 0), Process.ProcessDataModel.Value),
                pid: processes.data(processes.index(entry.row, 1), Process.ProcessDataModel.Value),
                usage: processes.data(processes.index(entry.row, column), Process.ProcessDataModel.FormattedValue),
                share: Number.isFinite(limit) && limit > 0 ? entry.value / limit : null
            }));
        }
        rankings = next;
        hasProcesses = count > 0;
    }

    Process.ProcessDataModel {
        id: processes
        enabled: root.observing
        flatList: true
        enabledAttributes: ["name", "pid"].concat(root.selectedMetrics.map(metric => metric.attribute))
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
        readonly property string ramShareText: metric.attribute === "vmRSS" && process?.share != null
            ? qsTr("%1% of system RAM").arg((process.share * 100).toLocaleString(Qt.locale(), "f", 2)) : ""
        height: Math.max(20, root.style.labelSize + 8)
        Accessible.role: Accessible.StaticText
        Accessible.name: qsTr("%1, PID %2, %3 %4")
            .arg(process?.name ?? "").arg(process?.pid ?? "").arg(metric.label).arg(process?.usage ?? "")
        Accessible.description: ramShareText
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 1
            anchors.bottomMargin: 1
            visible: entry.process?.share != null
            radius: 3
            color: Qt.alpha(root.style.foreground, 0.06)
            Rectangle {
                objectName: "processUsageBar"
                anchors.left: parent.left
                width: entry.process?.share > 0
                    ? Math.min(parent.width, Math.max(1, parent.width * entry.process.share)) : 0
                height: parent.height
                radius: parent.radius
                color: Qt.alpha(root.style.foreground, 0.20)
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
            + (entry.ramShareText ? "\n" + entry.ramShareText : "")
    }
}
