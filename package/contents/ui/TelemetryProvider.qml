import QtQuick

Item {
    visible: false
    property int samplingMs: 1000
    property bool initialized: false
    property var devices: []
    // One packet represents values received on the same timeline tick.
    signal reported(double timestamp, var readings)
}
