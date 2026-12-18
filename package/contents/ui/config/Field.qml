pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import "../lib/Preferences.js" as Preferences

Loader {
    id: root
    required property var spec
    required property var setting
    signal edited(var next)
    sourceComponent: spec.choices ? selectField
                   : spec.kind === "bool" ? toggleField
                   : spec.kind === "text" ? textField
                   : spec.kind === "color" ? colorField : spinField

    Component {
        id: toggleField
        Controls.CheckBox {
            checked: root.setting === true
            onToggled: root.edited(checked)
        }
    }
    Component {
        id: textField
        SettingTextField {}
    }
    Component {
        id: colorField
        RowLayout {
            SettingTextField {
                objectName: "input:" + root.spec.key
                Layout.fillWidth: true
            }
            Controls.Button {
                objectName: "choose:" + root.spec.key
                text: qsTr("Choose…")
                Accessible.name: root.spec.pickerLabel
                readonly property Dialogs.ColorDialog picker: Dialogs.ColorDialog {
                    title: root.spec.pickerLabel
                    onAccepted: root.edited(selectedColor.toString())
                }
                onClicked: {
                    picker.selectedColor = Preferences.color(root.setting)
                                         ? Qt.color(root.setting) : root.spec.fallbackColor;
                    picker.open();
                }
            }
        }
    }
    component SettingTextField: Controls.TextField {
        text: root.setting ?? ""
        placeholderText: root.spec.placeholder ?? ""
        maximumLength: root.spec.limit ?? (root.spec.kind === "color" ? 7 : 120)
        validator: root.spec.color || root.spec.kind === "color" ? colorValidator : null
        onTextEdited: if (acceptableInput || text === "") root.edited(text)
        onEditingFinished: if (!acceptableInput && text !== "") text = root.setting ?? ""
        RegularExpressionValidator {
            id: colorValidator
            regularExpression: /^(#[a-fA-F0-9]{6})?$/
        }
    }
    Component {
        id: spinField
        Controls.SpinBox {
            from: root.spec.min
            to: root.spec.max
            stepSize: root.spec.step ?? 1
            value: root.setting ?? root.spec.min
            editable: true
            textFromValue: (value, locale) => Number(value / (root.spec.scale ?? 1)).toLocaleString(
                locale, "f", root.spec.scale ? 1 : 0)
            valueFromText: (text, locale) => Math.round(Number.fromLocaleString(locale, text) * (root.spec.scale ?? 1))
            validator: DoubleValidator {
                bottom: root.spec.min / (root.spec.scale ?? 1)
                top: root.spec.max / (root.spec.scale ?? 1)
                decimals: root.spec.scale ? 1 : 0
            }
            onValueModified: root.edited(value)
        }
    }
    Component {
        id: selectField
        Controls.ComboBox {
            model: root.spec.choices
            currentIndex: root.setting ?? 0
            onActivated: index => root.edited(index)
        }
    }
}
