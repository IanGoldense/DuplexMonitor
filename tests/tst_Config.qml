pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import "../package/contents/ui/config" as Configuration
import "../package/contents/ui/lib/Preferences.js" as Preferences

Item {
    id: root
    width: 720
    height: 620
    Component { id: monitoring; Configuration.Monitoring {} }
    Component { id: appearance; Configuration.Appearance {} }
    Component { id: performance; Configuration.Performance {} }
    Component { id: development; Configuration.Development {} }
    Component { id: devices; Configuration.Devices {} }

    TestCase {
        name: "Configuration"
        when: windowShown
        function test_appearanceControls() {
            const app = createTemporaryObject(appearance, root, { width: 680, height: 580 });
            const label = findChild(app, "widgetLabel").item;
            compare(label.text, "Horizon");
            label.text = "Workstation GPU";
            label.textEdited();
            compare(app.cfg_widgetLabel, "Workstation GPU");
            label.clear();
            label.textEdited();
            compare(app.cfg_widgetLabel, "");

            const chooseForeground = findChild(app, "choose:foregroundColor");
            const chooseBackground = findChild(app, "choose:backgroundColor");
            compare(chooseForeground.enabled, false);
            compare(chooseBackground.enabled, false);
            findChild(app, "followTheme").edited(false);
            chooseForeground.click();
            const foreground = chooseForeground.picker;
            tryCompare(foreground, "visible", true);
            compare(foreground.selectedColor, Qt.color("#222222"));
            foreground.selectedColor = Qt.color("#aabbcc");
            foreground.accept();
            compare(app.cfg_foregroundColor, "#aabbcc");
            tryCompare(findChild(app, "input:foregroundColor"), "text", "#aabbcc");

            chooseBackground.click();
            const background = chooseBackground.picker;
            tryCompare(background, "visible", true);
            background.selectedColor = Qt.color("#142638");
            background.accept();
            compare(app.cfg_backgroundColor, "#142638");
            compare(app.cfg_foregroundColor, "#aabbcc");

            findChild(app, "showBackground").item.click();
            compare(app.cfg_showBackground, false);
            tryCompare(findChild(app, "backgroundOpacity"), "enabled", false);
            findChild(app, "showBackground").item.click();
            compare(app.cfg_showBackground, true);
            tryCompare(findChild(app, "backgroundOpacity"), "enabled", true);
            compare(app.cfg_backgroundColor, "#142638");
        }

        function test_nativePageControls() {
            const dimensions = { width: 680, height: 580 };
            const monitor = createTemporaryObject(monitoring, root, dimensions);
            verify(monitor);
            const history = findChild(monitor, "historySeconds");
            tryCompare(history.item, "value", 60);
            history.edited(150);
            compare(monitor.cfg_historySeconds, 150);
            const showProcesses = findChild(monitor, "showProcesses");
            tryCompare(showProcesses.item, "checked", true);
            showProcesses.item.click();
            compare(monitor.cfg_showProcesses, false);
            const app = createTemporaryObject(appearance, root, dimensions);
            verify(app);
            tryCompare(findChild(app, "backgroundOpacity").item, "value", 50);
            tryCompare(findChild(app, "foregroundColor"), "enabled", false);
            findChild(app, "followTheme").edited(false);
            tryCompare(findChild(app, "foregroundColor"), "enabled", true);
            const fill = findChild(app, "fillOpacity");
            tryCompare(fill.item, "value", 25);
            fill.edited(50);
            compare(app.cfg_fillOpacity, 50);
            const perf = createTemporaryObject(performance, root, dimensions);
            verify(perf);
            findChild(perf, "reduced").edited(true);
            tryCompare(findChild(perf, "smooth"), "enabled", false);
            const dev = createTemporaryObject(development, root, dimensions);
            verify(dev);
            findChild(dev, "simulation").edited(true);
            findChild(dev, "simulationCount").edited(6);
            findChild(dev, "scenario").edited(15);
            dev.update("sim:2", "utilization", 87);
            compare(dev.cfg_simulationCount, 6);
            compare(Preferences.decode(dev.cfg_simulationControls)["sim:2"].utilization, 87);
            const gpu = createTemporaryObject(devices, root, {
                width: 680, height: 580,
                settings: { simulation: true, simulationCount: 5, scenario: 12 }
            });
            verify(gpu);
            compare(gpu.devices.length, 5);
            const dialog = findChild(gpu, "gpuColorDialog");
            findChild(gpu, "choose:color:sim:0").click();
            tryCompare(dialog, "visible", true);
            compare(dialog.selectedColor.toString(), "#397ec0");
            dialog.reject();
            findChild(gpu, "choose:color:sim:1").click();
            tryCompare(dialog, "visible", true);
            compare(dialog.selectedColor.toString(), "#c36734");
            dialog.reject();
            compare(gpu.cfg_gpuAppearance, "{}");
            gpu.update("sim:2", "horizon", 1);
            compare(Preferences.decode(gpu.cfg_gpuAppearance)["sim:2"].horizon, 1);
            const field = findChild(gpu, "color:sim:2");
            field.edited("#234567");
            compare(Preferences.decode(gpu.cfg_gpuAppearance)["sim:2"].color, "#234567");
            const chooseLine = findChild(gpu, "choose:color:sim:2");
            const chooseInfill = findChild(gpu, "choose:infillColor:sim:2");
            chooseLine.click();
            tryCompare(dialog, "visible", true);
            compare(dialog.selectedColor, Qt.color("#234567"));
            dialog.selectedColor = Qt.color("#864422");
            dialog.reject();
            compare(field.item.text, "#234567");
            chooseLine.click();
            dialog.selectedColor = Qt.color("#864422");
            dialog.accept();
            tryCompare(field.item, "text", "#864422");
            compare(Preferences.decode(gpu.cfg_gpuAppearance)["sim:2"].color, "#864422");
            chooseInfill.click();
            tryCompare(dialog, "visible", true);
            compare(dialog.selectedColor, Qt.color("#864422"));
            dialog.selectedColor = Qt.color("#345678");
            dialog.accept();
            const infill = findChild(gpu, "infillColor:sim:2");
            tryCompare(infill.item, "text", "#345678");
            compare(Preferences.decode(gpu.cfg_gpuAppearance)["sim:2"],
                    { horizon: 1, color: "#864422", infillColor: "#345678" });
            infill.edited("");
            tryCompare(infill.item, "text", "");
            compare(field.item.text, "#864422");
            gpu.restore("sim:2");
            compare(gpu.cfg_gpuAppearance, "{}");
        }
    }
}
