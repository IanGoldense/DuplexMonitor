import QtQuick
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page
    property int cfg_historySeconds: 60
    property int cfg_samplingMs: 1000
    property int cfg_staleSeconds: 0
    property bool cfg_showProcesses: true

    SettingsForm {
        owner: page
        specs: [
            { key: "historySeconds", label: qsTr("History (seconds)"), min: 10, max: 900, step: 5 },
            { key: "samplingMs", label: qsTr("Requested interval (ms)"), min: 250, max: 10000, step: 250 },
            { key: "staleSeconds", label: qsTr("Stale timeout (seconds, 0 for automatic)"), min: 0, max: 120 },
            { key: "showProcesses", label: qsTr("Show top processes"), kind: "bool" }
        ]
    }
}
