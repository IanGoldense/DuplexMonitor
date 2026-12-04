import QtQuick
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page
    property bool cfg_followTheme: true
    property string cfg_foregroundColor: "#222222"
    property string cfg_backgroundColor: "#f7f7f7"
    property int cfg_backgroundOpacity: 100
    property bool cfg_showBorder: true
    property int cfg_borderWidth: 10
    property int cfg_waveWidth: 13
    property int cfg_fillOpacity: 25
    property int cfg_axisWidth: 10
    property int cfg_clearance: 8
    property bool cfg_showMajor: true
    property bool cfg_showMinor: true
    property bool cfg_showLabels: true
    property int cfg_legendSize: 11
    property string cfg_fontFamily: "monospace"

    SettingsForm {
        owner: page
        specs: [
            { key: "followTheme", label: qsTr("Follow Plasma theme"), kind: "bool" },
            { key: "foregroundColor", label: qsTr("Foreground color"), kind: "text", color: true, placeholder: "#222222", toggle: "followTheme", disableWhen: true },
            { key: "backgroundColor", label: qsTr("Background color"), kind: "text", color: true, placeholder: "#f7f7f7", toggle: "followTheme", disableWhen: true },
            { key: "backgroundOpacity", label: qsTr("Background opacity (%)"), min: 0, max: 100, step: 5 },
            { key: "showBorder", label: qsTr("Plot border"), kind: "bool" },
            { key: "borderWidth", label: qsTr("Border thickness (px)"), min: 5, max: 40, step: 5, scale: 10, toggle: "showBorder", disableWhen: false },
            { key: "waveWidth", label: qsTr("Waveform thickness (px)"), min: 5, max: 40, step: 5, scale: 10 },
            { key: "fillOpacity", label: qsTr("Graph fill opacity (%)"), min: 0, max: 100, step: 5 },
            { key: "axisWidth", label: qsTr("Axis thickness (px)"), min: 5, max: 40, step: 5, scale: 10 },
            { key: "clearance", label: qsTr("Axis half-clearance (px)"), min: 1, max: 32 },
            { key: "showMajor", label: qsTr("Major ticks"), kind: "bool" },
            { key: "showMinor", label: qsTr("Minor ticks"), kind: "bool" },
            { key: "showLabels", label: qsTr("Axis labels"), kind: "bool" },
            { key: "legendSize", label: qsTr("Legend text size (px)"), min: 8, max: 23 },
            { key: "fontFamily", label: qsTr("Font family"), kind: "text", placeholder: "monospace" }
        ]
    }
}
