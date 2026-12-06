pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.ksysguard.process as Process

Item {
    id: root
    required property GraphStyle style
    readonly property var metrics: [
        { attribute: "usage", label: qsTr("CPU"), empty: qsTr("No CPU activity reported") },
        { attribute: "vmRSS", label: qsTr("RAM"), empty: qsTr("No memory usage reported") },
        { attribute: "gpu_usage", label: qsTr("GPU"), empty: qsTr("No GPU activity reported") }
    ].filter(metric => processes.availableAttributes.includes(metric.attribute))
    readonly property var metric: metrics[metricPicker.currentIndex] ?? metrics[0]
    readonly property bool observing: visible && root.Window.window?.visible === true
    property var entries: []
    property bool hasProcesses: false

    onMetricChanged: Qt.callLater(root.refresh)

    function refresh() {
        if (!observing || !metric)
            return;
        const limit = metric.attribute === "vmRSS"
            ? processes.headerData(2, Qt.Horizontal, Process.ProcessDataModel.Maximum) : 100;
        const ranking = [];
        const count = processes.rowCount();
        for (let row = 0; row < count; ++row) {
            const value = processes.data(processes.index(row, 2), Process.ProcessDataModel.Value);
            if (typeof value === "number" && Number.isFinite(value) && value > 0)
                ranking.push({ row: row, value: value });
        }
        ranking.sort((a, b) => b.value - a.value || a.row - b.row);
        entries = ranking.slice(0, 8).map(entry => ({
            name: processes.data(processes.index(entry.row, 0), Process.ProcessDataModel.Value),
            pid: processes.data(processes.index(entry.row, 1), Process.ProcessDataModel.Value),
            usage: processes.data(processes.index(entry.row, 2), Process.ProcessDataModel.FormattedValue),
            share: Number.isFinite(limit) && limit > 0 ? entry.value / limit : null
        }));
        hasProcesses = count > 0;
    }

    Process.ProcessDataModel {
        id: processes
        enabled: root.observing
        flatList: true
        enabledAttributes: root.metric ? ["name", "pid", root.metric.attribute] : []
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
            Controls.ComboBox {
                id: metricPicker
                objectName: "processMetric"
                Layout.preferredWidth: Math.max(68, implicitContentWidth + leftPadding + rightPadding)
                Layout.maximumWidth: root.width / 2
                model: root.metrics
                textRole: "label"
                Accessible.name: qsTr("Rank processes by resource")
            }
        }
        ListView {
            id: list
            objectName: "processList"
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: count > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.entries.length
            Controls.ScrollBar.vertical: Controls.ScrollBar {
                policy: list.contentHeight > list.height ? Controls.ScrollBar.AlwaysOn
                                                         : Controls.ScrollBar.AlwaysOff
                width: 8
            }
            delegate: Item {
                id: entry
                required property int index
                readonly property var process: root.entries[index]
                readonly property string ramShareText: root.metric?.attribute === "vmRSS" && process?.share != null
                    ? qsTr("%1% of system RAM").arg((process.share * 100).toLocaleString(Qt.locale(), "f", 2)) : ""
                width: list.width - (list.contentHeight > list.height ? 9 : 0)
                height: Math.max(20, root.style.labelSize + 8)
                Accessible.role: Accessible.StaticText
                Accessible.name: qsTr("%1, PID %2, %3 %4")
                    .arg(process?.name ?? "").arg(process?.pid ?? "").arg(root.metric?.label ?? "").arg(process?.usage ?? "")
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
        Text {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: list.count === 0
            text: root.hasProcesses && root.metric ? root.metric.empty : qsTr("Collecting process data…")
            wrapMode: Text.WordWrap
            font.family: root.style.fontFamily
            font.pixelSize: root.style.labelSize
            color: root.style.foreground
            opacity: 0.75
        }
    }
}
