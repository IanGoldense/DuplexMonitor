import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: qsTr("Monitoring")
        icon: "utilities-system-monitor"
        source: "config/Monitoring.qml"
    }
    ConfigCategory {
        name: qsTr("Appearance")
        icon: "preferences-desktop-color"
        source: "config/Appearance.qml"
    }
    ConfigCategory {
        name: qsTr("GPU Appearance")
        icon: "video-display"
        source: "config/Devices.qml"
    }
    ConfigCategory {
        name: qsTr("Animation and Performance")
        icon: "preferences-desktop-effects"
        source: "config/Performance.qml"
    }
    ConfigCategory {
        name: qsTr("Development")
        icon: "applications-development"
        source: "config/Development.qml"
    }
}
