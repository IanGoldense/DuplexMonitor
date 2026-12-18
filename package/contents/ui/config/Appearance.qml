import QtQuick
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    id: page
    property string cfg_widgetLabel: "Horizon"
    property bool cfg_followTheme: true
    property string cfg_foregroundColor: "#222222"
    property bool cfg_showBackground: true
    property string cfg_backgroundColor: "#f7f7f7"
    property int cfg_backgroundOpacity: 50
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
            { key: "widgetLabel", label: qsTr("Widget label"), kind: "text", placeholder: qsTr("Hidden") },
            { key: "followTheme", label: qsTr("Follow Plasma theme"), kind: "bool" },
            { key: "foregroundColor", label: qsTr("Foreground color"), kind: "color",
              pickerLabel: qsTr("Choose foreground color"), fallbackColor: page.Kirigami.Theme.textColor,
              placeholder: qsTr("Use Plasma theme"), toggle: "followTheme", disableWhen: true },
            { key: "showBackground", label: qsTr("Show widget background"), kind: "bool" },
            { key: "backgroundColor", label: qsTr("Background color"), kind: "color",
              pickerLabel: qsTr("Choose background color"), fallbackColor: page.Kirigami.Theme.backgroundColor,
              placeholder: qsTr("Use Plasma theme"), toggle: "followTheme", disableWhen: true },
            { key: "backgroundOpacity", label: qsTr("Background opacity (%)"), min: 0, max: 100, step: 5,
              toggle: "showBackground", disableWhen: false },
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
