pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    id: root
    required property var specs
    required property QtObject owner

    Repeater {
        model: root.specs
        Field {
            id: field
            required property var modelData
            spec: modelData
            objectName: spec.key
            Kirigami.FormData.label: spec.label
            setting: root.owner["cfg_" + spec.key]
            enabled: spec.toggle === undefined || (root.owner["cfg_" + spec.toggle] !== spec.disableWhen)
            onEdited: next => root.owner["cfg_" + spec.key] = next
        }
    }
}
