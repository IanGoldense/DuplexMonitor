import QtQuick

QtObject {
    required property string deviceId
    property string systemName
    property string sensor
    property string kind
    property string status: sensor ? "waiting" : "unsupported"
    property real value: NaN
    property double waitingSince: -1
    property double lastValid: -1
    property double lastReport: -1
    property double removedAt: -1
    property int cadence: 1000
    property var history: []
    property var appearance
    readonly property string displayName: appearance?.name || systemName
}
