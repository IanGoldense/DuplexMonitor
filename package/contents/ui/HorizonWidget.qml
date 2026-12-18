pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: root
    required property GpuStore store
    required property GraphStyle style
    property string widgetLabel: ""
    property bool showProcesses: true
    property var processMetrics: ["usage"]
    property bool simulation: false
    property bool freeze: false
    readonly property real layoutMargin: width < 300 && height < 160 ? 5 : style.margin
    signal graphRendered(real elapsed)
    signal processMetricsEdited(var metrics)

    implicitWidth: style.preferredWidth
    implicitHeight: style.preferredHeight
    Layout.minimumWidth: style.minimumWidth
    Layout.minimumHeight: style.minimumHeight
    Layout.preferredWidth: style.preferredWidth
    Layout.preferredHeight: style.preferredHeight

    Rectangle {
        anchors.fill: parent
        color: root.style.background
        opacity: root.style.backgroundOpacity
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.layoutMargin
        anchors.rightMargin: processSidebar.visible ? processSidebar.width + 2 * root.layoutMargin : 0
        spacing: 2
        RowLayout {
            Layout.fillWidth: true
            visible: title.text.length > 0 || root.simulation
            spacing: root.layoutMargin
            Text {
                id: title
                objectName: "widgetLabel"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                visible: text.length > 0
                text: root.widgetLabel.trim()
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignLeft
                maximumLineCount: 1
                elide: Text.ElideRight
                color: root.style.foreground
                font.family: root.style.fontFamily
                font.pixelSize: root.style.labelSize
                font.bold: true
            }
            Text {
                visible: root.simulation
                text: qsTr("SIMULATION")
                color: root.style.foreground
                font.family: root.style.fontFamily
                font.pixelSize: root.style.labelSize
                font.bold: true
            }
        }
        HorizonGraph {
            id: graph
            objectName: "graph"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 42
            store: root.store
            style: root.style
            freeze: root.freeze
            onRendered: elapsed => root.graphRendered(elapsed)

            Text {
                width: parent.width - 40
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.max(0, graph.height * 0.27 - height / 2)
                visible: root.store.devices.length === 0
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font.family: root.style.fontFamily
                font.pixelSize: root.style.labelSize
                color: root.style.foreground
                text: root.store.initialized ? qsTr("No GPUs exposed") : qsTr("Discovering GPUs…")
            }
        }
        GpuLegend {
            objectName: "legend"
            Layout.fillWidth: true
            Layout.rightMargin: root.layoutMargin
            Layout.preferredHeight: topInset + Math.min(wantedHeight, root.height < 155 ? rowHeight
                                                        : Math.max(rowHeight, Math.floor(root.height * 0.32 / rowHeight) * rowHeight))
            visible: root.store.devices.length > 0
            store: root.store
            style: root.style
            inspectionTime: graph.inspectionTime
        }
    }
    Loader {
        id: processSidebar
        objectName: "processSidebar"
        active: root.showProcesses && !root.simulation
        visible: active && root.width >= 440
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.layoutMargin
        width: Math.min(240, Math.round(root.width * 0.38))
        sourceComponent: ProcessSidebar {
            store: root.store
            style: root.style
            enabledMetrics: root.processMetrics
            onMetricsEdited: next => root.processMetricsEdited(next)
        }
    }
}
