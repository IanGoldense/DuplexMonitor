import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page
    property bool cfg_smooth: false
    property bool cfg_supplementary: true
    property bool cfg_reduced: false
    property int cfg_framesPerSecond: 12

    ColumnLayout {
        SettingsForm {
            Layout.fillWidth: true
            owner: page
            specs: [
                { key: "smooth", label: qsTr("Smooth scrolling"), kind: "bool", toggle: "reduced", disableWhen: true },
                { key: "framesPerSecond", label: qsTr("Scroll frames per second"), min: 4, max: 30, toggle: "smooth", disableWhen: false },
                { key: "supplementary", label: qsTr("Supplementary hover animations"), kind: "bool" },
                { key: "reduced", label: qsTr("Reduced-resource rendering"), kind: "bool" }
            ]
        }
        Controls.Label {
            text: qsTr("Reduced-resource rendering pauses smooth scrolling and graph hover inspection.")
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }
}
