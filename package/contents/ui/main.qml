pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "lib/Preferences.js" as Preferences

PlasmoidItem {
    id: root
    readonly property var settings: Plasmoid.configuration

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation
    implicitWidth: appearance.preferredWidth
    implicitHeight: appearance.preferredHeight
    Layout.minimumWidth: appearance.minimumWidth
    Layout.minimumHeight: appearance.minimumHeight
    Layout.preferredWidth: appearance.preferredWidth
    Layout.preferredHeight: appearance.preferredHeight

    GraphStyle {
        id: appearance
        foreground: !root.settings.followTheme && Preferences.color(root.settings.foregroundColor)
                    ? Qt.color(root.settings.foregroundColor) : root.Kirigami.Theme.textColor
        background: !root.settings.followTheme && Preferences.color(root.settings.backgroundColor)
                    ? Qt.color(root.settings.backgroundColor) : root.Kirigami.Theme.backgroundColor
        backgroundOpacity: root.settings.showBackground ? root.settings.backgroundOpacity / 100 : 0
        showBorder: root.settings.showBorder
        borderWidth: root.settings.borderWidth / 10
        waveWidth: root.settings.waveWidth / 10
        fillOpacity: root.settings.fillOpacity / 100
        axisWidth: root.settings.axisWidth / 10
        clearance: root.settings.clearance
        showMajor: root.settings.showMajor
        showMinor: root.settings.showMinor
        showLabels: root.settings.showLabels
        fontFamily: root.settings.fontFamily.trim() || "monospace"
        legendSize: root.settings.legendSize
        smooth: root.settings.smooth
        supplementary: root.settings.supplementary
        reduced: root.settings.reduced
        framesPerSecond: root.settings.framesPerSecond
    }
    Component {
        id: liveSource
        SystemGpuProvider {
            samplingMs: history.samplingMs
        }
    }
    Component {
        id: simulatedSource
        SimulatedGpuProvider {
            samplingMs: history.samplingMs
            gpuCount: root.settings.simulationCount
            scenario: root.settings.scenario
            manualControls: root.settings.simulationControls
        }
    }
    Loader {
        id: telemetry
        sourceComponent: root.settings.simulation ? simulatedSource : liveSource
    }
    GpuStore {
        id: history
        provider: telemetry.item as TelemetryProvider
        historyMs: root.settings.historySeconds * 1000
        samplingMs: root.settings.samplingMs
        staleMs: root.settings.staleSeconds * 1000
        customizations: root.settings.gpuAppearance
        swap: root.settings.swap
    }

    fullRepresentation: HorizonWidget {
        store: history
        style: appearance
        widgetLabel: root.settings.widgetLabel
        showProcesses: root.settings.showProcesses
        processMetrics: root.settings.processMetrics
        simulation: root.settings.simulation
        onProcessMetricsEdited: next => root.settings.processMetrics = next
    }
}
