pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import "lib/History.js" as History

Item {
    id: root
    required property GpuStore store
    required property GraphStyle style
    property double inspectionTime: -1
    readonly property int columns: Math.max(1, Math.min(store.devices.length,
        Math.floor(width / Math.max(width < 360 ? 112 : 178, style.legendSize * 10))))
    readonly property int rowHeight: Math.max(22, style.legendSize + 11)
    readonly property int rowCount: Math.ceil(store.devices.length / columns)
    readonly property int wantedHeight: rowCount * rowHeight
    readonly property int topInset: 5

    function description(status) {
        switch (status) {
        case "live": return qsTr("Live");
        case "stale": return qsTr("Stale");
        case "removed": return qsTr("Removed");
        case "unsupported": return qsTr("Utilization unsupported");
        case "waiting": return qsTr("Waiting for telemetry");
        default: return qsTr("Telemetry unavailable");
        }
    }

    Rectangle {
        width: parent.width
        height: 1
        color: root.style.foreground
        opacity: 0.35
    }
    Flickable {
        id: scroll
        anchors.fill: parent
        anchors.topMargin: root.topInset
        contentHeight: root.wantedHeight
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        Controls.ScrollBar.vertical: Controls.ScrollBar {
            policy: scroll.contentHeight > scroll.height ? Controls.ScrollBar.AlwaysOn
                                                          : Controls.ScrollBar.AlwaysOff
            width: 8
        }

        Grid {
            width: scroll.width - (scroll.contentHeight > scroll.height ? 9 : 0)
            columns: root.columns
            columnSpacing: root.style.legendSpacing
            Repeater {
                model: root.store.devices
                delegate: Item {
                    id: entry
                    required property GpuState modelData
                    readonly property var appearance: modelData.appearance ?? {}
                    readonly property color ink: appearance.color ? Qt.color(appearance.color) : root.style.foreground
                    readonly property color infill: appearance.infillColor ? Qt.color(appearance.infillColor) : ink
                    readonly property bool lower: appearance.horizon === 1
                    readonly property string horizonText: lower ? qsTr("Lower") : qsTr("Upper")
                    readonly property bool historical: root.inspectionTime >= 0
                    readonly property var inspected: historical
                        ? History.at(modelData.history, root.inspectionTime, modelData.status === "live") : null
                    readonly property string valueText: {
                        if (historical)
                            return inspected === null ? "—" : qsTr("%1%").arg(Math.round(inspected));
                        if (modelData.status === "live")
                            return qsTr("%1%").arg(Math.round(modelData.value));
                        if (modelData.status === "stale")
                            return qsTr("stale");
                        if (modelData.status === "removed")
                            return qsTr("out");
                        return "—";
                    }
                    width: Math.max(1, (parent.width - (root.columns - 1) * root.style.legendSpacing) / root.columns)
                    height: root.rowHeight
                    Accessible.role: Accessible.StaticText
                    Accessible.name: modelData.displayName + " " + valueText
                    Accessible.description: qsTr("%1 horizon · %2").arg(horizonText).arg(root.description(modelData.status))
                    RowLayout {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.min(parent.width - 6, root.style.legendSize * 30)
                        spacing: entry.width >= 165 ? 7 : 4
                        Text {
                            id: valueLabel
                            objectName: "legendValue:" + entry.modelData.deviceId
                            Layout.preferredWidth: Math.min(entry.width * 0.49,
                                Math.ceil(Math.max(valueMetrics.advanceWidth(qsTr("%1%").arg(100)),
                                                   valueMetrics.advanceWidth(qsTr("stale")),
                                                   valueMetrics.advanceWidth(qsTr("out")))))
                            horizontalAlignment: Text.AlignRight
                            text: entry.valueText
                            elide: Text.ElideRight
                            font.family: root.style.fontFamily
                            font.pixelSize: root.style.legendSize + (entry.width >= 165 ? 4 : 1)
                            font.bold: true
                            color: root.style.foreground
                            opacity: entry.historical || entry.modelData.status === "live" ? 1 : 0.65
                        }
                        Rectangle {
                            objectName: "legendSwatch:" + entry.modelData.deviceId
                            implicitWidth: Math.max(15, root.style.legendSize + (entry.width >= 165 ? 7 : 4))
                            implicitHeight: implicitWidth
                            radius: 3
                            color: Qt.alpha(entry.infill, root.style.fillOpacity)
                            border.color: entry.ink
                            opacity: entry.modelData.status === "removed" ? 0.45 : 1
                            Text {
                                anchors.centerIn: parent
                                text: entry.lower ? "↓" : "↑"
                                font.pixelSize: root.style.legendSize
                                color: root.style.foreground
                            }
                        }
                        Rectangle {
                            implicitWidth: 1
                            implicitHeight: root.style.legendSize + 2
                            color: root.style.foreground
                            opacity: 0.35
                        }
                        Text {
                            Layout.fillWidth: true
                            text: entry.modelData.displayName
                            elide: Text.ElideRight
                            font.family: root.style.fontFamily
                            font.pixelSize: root.style.legendSize
                            color: root.style.foreground
                        }
                        FontMetrics {
                            id: valueMetrics
                            font: valueLabel.font
                        }
                    }
                    HoverHandler { id: hover }
                    Controls.ToolTip.visible: hover.hovered
                    Controls.ToolTip.delay: root.style.supplementary && !root.style.reduced ? 350 : 0
                    Controls.ToolTip.text: qsTr("%1 · %2 horizon\n%3 · %4")
                        .arg(entry.modelData.displayName)
                        .arg(entry.horizonText)
                        .arg(root.description(entry.modelData.status))
                        .arg(entry.modelData.deviceId)
                        + (entry.modelData.status !== "live" && entry.modelData.lastValid >= 0
                           ? qsTr("\nLast valid: %1%").arg(Math.round(entry.modelData.value)) : "")
                }
            }
        }
    }
}
