import QtQuick

QtObject {
    property color foreground: "#222222"
    property color background: "#f7f7f7"
    property real backgroundOpacity: 0.5
    property bool showBorder: true
    property real borderWidth: 1
    property real waveWidth: 1.3
    property real fillOpacity: 0.25
    property real axisWidth: 1
    property real clearance: 8
    property bool showMajor: true
    property bool showMinor: true
    property bool showLabels: true
    property string fontFamily: "monospace"
    property int labelSize: 11
    property int legendSize: 11
    property bool smooth: false
    property bool supplementary: true
    property bool reduced: false
    property int framesPerSecond: 12

    readonly property int preferredWidth: 480
    readonly property int preferredHeight: 240
    readonly property int minimumWidth: 240
    readonly property int minimumHeight: 120
    readonly property int margin: 8
    readonly property int hoverDuration: 110
    readonly property int legendSpacing: 4
    readonly property var paint: ({
        foreground: foreground, showBorder: showBorder, borderWidth: borderWidth,
        waveWidth: waveWidth, fillOpacity: fillOpacity, axisWidth: axisWidth,
        showMajor: showMajor, showMinor: showMinor
    })
}
