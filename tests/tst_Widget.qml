pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import "../package/contents/ui" as Horizon
import "../package/contents/ui/lib/Geometry.js" as Geometry
import "../package/contents/ui/lib/History.js" as History
import "../package/contents/ui/lib/Simulation.js" as Simulation

Item {
    id: container
    width: 1000
    height: 690
    Component {
        id: nativeSource
        Horizon.SystemGpuProvider { monitor: false }
    }
    Component {
        id: fixture
        Item {
            id: frame
            property alias feed: source
            property alias history: model
            property alias style: graphStyle
            property alias widget: monitor

            Horizon.TelemetryProvider {
                id: source
                initialized: true
            }
            Horizon.GpuStore {
                id: model
                provider: source
                keepTime: false
            }
            Horizon.GraphStyle {
                id: graphStyle
            }
            Horizon.HorizonWidget {
                id: monitor
                store: model
                style: graphStyle
                anchors.fill: parent
                simulation: true
                freeze: true
                onProcessMetricsEdited: next => monitor.processMetrics = next
            }
        }
    }

    TestCase {
        name: "Widget"
        when: windowShown

        function sample(id, reading) {
            return { id: id, value: reading, cadence: 1000 };
        }

        function test_widgetLabel() {
            const frame = createTemporaryObject(fixture, container, { width: 240, height: 120 });
            const widget = frame.widget;
            widget.showProcesses = false;
            widget.simulation = false;
            const label = findChild(widget, "widgetLabel");
            const graph = findChild(widget, "graph");
            tryCompare(label, "visible", false);
            tryVerify(() => graph.mapToItem(widget, 0, 0).y === widget.layoutMargin);

            widget.widgetLabel = "  GPU <Lab> telemetry with a label wider than the compact widget  ";
            tryCompare(label, "visible", true);
            compare(label.text, widget.widgetLabel.trim());
            compare(label.textFormat, Text.PlainText);
            compare(label.horizontalAlignment, Text.AlignLeft);
            compare(label.mapToItem(widget, 0, 0).x, widget.layoutMargin);
            tryVerify(() => label.truncated && graph.mapToItem(widget, 0, 0).y > widget.layoutMargin);
            frame.style.foreground = "#aabbcc";
            compare(label.color, Qt.color("#aabbcc"));

            widget.widgetLabel = "  ";
            tryCompare(label, "visible", false);
            tryVerify(() => graph.mapToItem(widget, 0, 0).y === widget.layoutMargin);
        }

        function test_stateTransitions() {
            const frame = createTemporaryObject(fixture, container, { width: 480, height: 240 });
            verify(frame);
            const time = Date.now();
            frame.history.resetClock(time);
            const entries = Simulation.describe(3, 9, 0);
            frame.history.reconcile(entries, time);
            const first = frame.history.byId["sim:0"];
            const unsupported = frame.history.byId["sim:2"];
            compare(first.status, "waiting");
            compare(unsupported.status, "unsupported");
            compare(first.history.length, 0);
            frame.history.ingest(time + 1000, [sample("sim:0", 0), sample("sim:1", 66)]);
            compare(first.status, "live");
            compare(first.value, 0);
            compare(first.history[0].time, frame.history.byId["sim:1"].history[0].time);
            frame.history.ingest(time + 2000, [sample("sim:0", null)]);
            compare(first.status, "unavailable");
            frame.history.advance(time + 6500);
            compare(first.status, "stale");
            frame.history.ingest(time + 7000, [sample("sim:0", 80)]);
            compare(first.history.map(point => point.value), [0, null, 80]);
            frame.history.reconcile(entries.slice().reverse(), time + 8000);
            compare(frame.history.byId["sim:0"], first);
            compare(first.history.length, 3);
            frame.history.reconcile(entries.slice(1), time + 8600);
            compare(first.status, "removed");
            compare(first.history[first.history.length - 1].value, null);
            frame.history.advance(time + 70000);
            compare(frame.history.byId["sim:0"], undefined);
            compare(frame.history.devices.length, 2);
        }

        function test_fastSamplingWithSlowNativeGpu() {
            const frame = createTemporaryObject(fixture, container, { width: 480, height: 240 });
            const source = createTemporaryObject(nativeSource, container, { samplingMs: 500 });
            const store = frame.history;
            store.provider = source;
            store.samplingMs = source.samplingMs;
            const time = Date.now();
            store.resetClock(time);
            source.devices = Simulation.describe(2, 0, 0);
            const discrete = store.byId["sim:0"];
            const integrated = store.byId["sim:1"];
            for (let elapsed = 0; elapsed <= 6000; elapsed += 500) {
                store.advance(time + elapsed);
                const readings = [{ id: "sim:1", value: 20, cadence: 500 }];
                if (elapsed % 2000 === 0)
                    readings.push({ id: "sim:0", value: 40, cadence: 500 });
                source.reported(time + elapsed, readings);
                compare(discrete.status, "live");
                compare(integrated.status, "live");
            }
            compare(discrete.history.map(point => point.value), [40, 40, 40, 40]);
            compare(integrated.history.length, 13);
            const graph = findChild(frame.widget, "graph");
            store.advance(time + 8000);
            compare(discrete.status, "live");
            compare(Geometry.segments(discrete.history, store.now, store.historyMs, graph.area, 0, true).length, 1);
            compare(History.at(discrete.history, time + 1000), 40);
            compare(History.at(discrete.history, store.now, true), 40);

            store.advance(time + 9001);
            compare(discrete.status, "stale");
            compare(discrete.history[discrete.history.length - 1].value, null);
            store.staleMs = 1000;
            source.reported(time + 10000, [{ id: "sim:0", value: 50, cadence: 500 }]);
            store.advance(time + 11001);
            compare(discrete.status, "stale");
            compare(discrete.history[discrete.history.length - 1].time, time + 11000);
        }

        function test_suspendAndWindowChanges() {
            const frame = createTemporaryObject(fixture, container);
            const time = Date.now();
            frame.history.resetClock(time);
            frame.history.reconcile(Simulation.describe(1, 0, 0), time);
            const gpu = frame.history.byId["sim:0"];
            frame.history.ingest(time + 1, [sample("sim:0", 50)]);
            frame.history.advance(time + 18000);
            compare(gpu.status, "stale");
            frame.history.ingest(time + 20000, [sample("sim:0", 90)]);
            compare(gpu.history.map(point => point.value), [50, null, 90]);
            frame.history.historyMs = 10000;
            frame.history.advance(time + 20000);
            verify(gpu.history.length <= 2);
            compare(gpu.history[gpu.history.length - 1].value, 90);
            frame.history.advance(time - 20000);
            compare(gpu.history.length, 0);
            compare(gpu.status, "waiting");
        }

        function test_responsive_data() {
            return [{ tag: "empty", w: 240, h: 120, gpus: 0, scenario: 0, dark: false },
                    { tag: "minimum", w: 240, h: 120, gpus: 4, scenario: 12, dark: false },
                    { tag: "tall", w: 260, h: 600, gpus: 8, scenario: 11, dark: true },
                    { tag: "shallow", w: 880, h: 145, gpus: 4, scenario: 9, dark: true },
                    { tag: "square", w: 360, h: 360, gpus: 1, scenario: 4, dark: false },
                    { tag: "preferred", w: 480, h: 240, gpus: 2, scenario: 0, dark: false }];
        }

        function test_responsive(data) {
            const frame = createTemporaryObject(fixture, container, { width: data.w, height: data.h });
            const end = Date.now();
            frame.history.resetClock(end - 3000);
            if (data.dark) {
                frame.style.foreground = "#f2f2f2";
                frame.style.background = "#191919";
            }
            const devices = Simulation.describe(data.gpus, data.scenario, 0);
            frame.history.reconcile(devices, end - 3000);
            for (let index = 0; index < 4; ++index)
                frame.history.ingest(end - 3000 + index * 1000, Simulation.packet(devices, data.scenario, index, 1000, {}));
            const graph = findChild(frame.widget, "graph");
            const legend = findChild(frame.widget, "legend");
            tryVerify(() => graph.mapToItem(frame.widget, graph.width, 0).x === frame.width);
            compare(frame.history.devices.length, data.gpus);
            verify(graph.height > 42);
            fuzzyCompare(graph.area.center, (graph.area.top + graph.area.bottom) / 2, 0.01);
            verify(legend.y + legend.height <= frame.height);
            waitForRendering(frame);
            if (devices.length > 0) {
                const value = findChild(legend, "legendValue:" + devices[0].id);
                const swatch = findChild(legend, "legendSwatch:" + devices[0].id);
                verify(value.width > 0 && value.x + value.width < swatch.x);
            }
            const existing = frame.history.devices[0]?.history;
            frame.width += 41;
            frame.height += 66;
            tryCompare(graph, "width", frame.width - frame.widget.layoutMargin);
            compare(frame.history.historyMs, 60000);
            compare(frame.history.devices[0]?.history, existing);
        }

        function test_processSidebarLayout() {
            const frame = createTemporaryObject(fixture, container, { width: 480, height: 240 });
            const widget = frame.widget;
            const graph = findChild(widget, "graph");
            const sidebar = findChild(widget, "processSidebar");
            verify(!sidebar.active);
            widget.simulation = false;
            tryCompare(sidebar, "visible", true);
            verify(sidebar.item);
            tryCompare(sidebar.item, "observing", true);
            tryVerify(() => graph.mapToItem(widget, graph.width, 0).x < sidebar.x);
            frame.width = 420;
            tryCompare(sidebar, "visible", false);
            tryCompare(sidebar.item, "observing", false);
            tryCompare(graph, "width", frame.width - widget.layoutMargin);
            frame.width = 480;
            tryCompare(sidebar, "visible", true);
            tryVerify(() => findChild(sidebar, "processSection:usage")?.visible);
            widget.showProcesses = false;
            tryCompare(sidebar, "visible", false);
            tryCompare(sidebar, "item", null);
            tryCompare(graph, "width", frame.width - widget.layoutMargin);
        }

        function test_processMetricChecklist() {
            const frame = createTemporaryObject(fixture, container, { width: 480, height: 240 });
            frame.widget.simulation = false;
            const sidebar = findChild(frame.widget, "processSidebar").item;
            const button = findChild(sidebar, "processMetric");
            const popup = findChild(sidebar, "processMetricPopup");
            mouseClick(button);
            tryCompare(popup, "opened", true);
            const cpu = findChild(popup.contentItem, "processMetric:usage");
            const ram = findChild(popup.contentItem, "processMetric:vmRSS");
            verify(cpu && ram);
            compare(cpu.checked, true);
            compare(ram.checked, false);
            mouseClick(ram);
            compare(frame.widget.processMetrics, ["usage", "vmRSS"]);
            verify(popup.opened);
            tryVerify(() => findChild(sidebar, "processSection:usage")?.visible);
            tryVerify(() => findChild(sidebar, "processSection:vmRSS")?.visible);
            const gpu = findChild(popup.contentItem, "processMetric:gpu_usage");
            if (gpu) {
                mouseClick(gpu);
                compare(frame.widget.processMetrics, ["usage", "vmRSS", "gpu_usage"]);
                tryVerify(() => findChild(sidebar, "processSection:gpu_usage")?.visible);
                mouseClick(gpu);
                compare(frame.widget.processMetrics, ["usage", "vmRSS"]);
            }
            mouseClick(cpu);
            compare(frame.widget.processMetrics, ["vmRSS"]);
            tryCompare(findChild(sidebar, "processList"), "visible", true);
            tryVerify(() => !findChild(sidebar, "processSection:usage"));
            mouseClick(ram);
            compare(frame.widget.processMetrics, []);
            tryCompare(findChild(sidebar, "processList"), "visible", false);
            tryCompare(sidebar, "observing", false);
            keyClick(Qt.Key_Escape);
            tryCompare(popup, "opened", false);
        }

        function test_processUsageBars() {
            const frame = createTemporaryObject(fixture, container, { width: 480, height: 240 });
            frame.widget.simulation = false;
            const sidebar = findChild(frame.widget, "processSidebar").item;
            verify(waitForRendering(sidebar));
            sidebar.rankings = { usage: [
                { name: "worker", pid: 1, usage: "140%", share: 1.4, gpuName: "Granite Ridge [Radeon 610M]" },
                { name: "editor", pid: 2, usage: "50%", share: 0.5, gpuName: "AD103 [GeForce RTX 4080 SUPER]" },
                { name: "logger", pid: 3, usage: "0.2%", share: 0.002, gpuName: "Granite Ridge [Radeon 610M]" },
                { name: "service", pid: 4, usage: "—", share: null }
            ] };
            const section = findChild(sidebar, "processSection:usage");
            tryVerify(() => findChild(section, "processRow:3") !== null);
            const saturated = findChild(findChild(section, "processRow:0"), "processUsageBar");
            const half = findChild(findChild(section, "processRow:1"), "processUsageBar");
            const small = findChild(findChild(section, "processRow:2"), "processUsageBar");
            const unknown = findChild(findChild(section, "processRow:3"), "processUsageBar");
            verify(saturated.parent.width > 0);
            compare(saturated.width, saturated.parent.width);
            compare(half.width, half.parent.width / 2);
            compare(small.width, 1);
            compare(unknown.width, 0);
            verify(!unknown.visible);
            compare(saturated.parent.color, Qt.alpha(frame.style.foreground, 0.06));
            compare(saturated.color, Qt.alpha(frame.style.foreground, 0.20));

            const devices = Simulation.describe(2, 0, 0);
            devices[0].name = "NVIDIA GeForce RTX 4080 SUPER";
            devices[1].name = "Granite Ridge [Radeon 610M]";
            const time = Date.now();
            frame.history.reconcile(devices, time);
            const discrete = findChild(frame.widget, "legendSwatch:sim:0");
            const integrated = findChild(frame.widget, "legendSwatch:sim:1");
            compare(saturated.parent.color, Qt.alpha(integrated.border.color, 0.12));
            compare(half.parent.color, Qt.alpha(discrete.border.color, 0.12));
            compare(small.parent.color, saturated.parent.color);
            compare(saturated.color, Qt.alpha(integrated.border.color, 0.30));
            compare(half.color, Qt.alpha(discrete.border.color, 0.30));
            compare(unknown.color, Qt.alpha(frame.style.foreground, 0.20));

            frame.history.customizations = '{"sim:1":{"name":"Secondary","color":"#c03040","infillColor":"#308030"}}';
            compare(saturated.parent.color, Qt.alpha(Qt.color("#c03040"), 0.12));
            compare(saturated.color, Qt.alpha(Qt.color("#c03040"), 0.30));
            compare(small.parent.color, saturated.parent.color);
            compare(half.color, Qt.alpha(discrete.border.color, 0.30));
            compare(findChild(section, "processRow:0").details, "GPU: Secondary");

            frame.history.reconcile(devices.concat({ id: "other", name: "AMD Radeon 610M", sensor: "other/usage" }), time);
            compare(saturated.color, Qt.alpha(frame.style.foreground, 0.20));
            frame.history.reconcile([devices[0]], time);
            compare(saturated.color, Qt.alpha(frame.style.foreground, 0.20));
            compare(half.color, Qt.alpha(discrete.border.color, 0.30));
        }

        function test_seriesColors() {
            const frame = createTemporaryObject(fixture, container, { width: 480, height: 240 });
            frame.style.showLabels = false;
            frame.style.showMajor = false;
            frame.style.showMinor = false;
            frame.style.waveWidth = 2;
            frame.style.background = "white";
            frame.style.backgroundOpacity = 1;
            frame.style.foreground = "black";
            const end = Date.now();
            frame.history.resetClock(end - 60000);
            frame.history.reconcile(Simulation.describe(2, 0, 0), end - 60000);
            for (let i = 0; i <= 58; ++i) {
                frame.history.ingest(end - 60000 + 1000 * i,
                                    [sample("sim:0", 55), sample("sim:1", 55)]);
            }
            frame.history.advance(end);
            const graph = findChild(frame.widget, "graph");
            verify(waitForRendering(graph));
            const origin = graph.mapToItem(container, 0, 0);
            const scale = frame.Screen.devicePixelRatio;
            const colorAt = (pixels, x, y) => pixels.pixel(Math.floor((x + origin.x + 0.5) * scale),
                                                          Math.floor((y + origin.y + 0.5) * scale));
            const pixels = grabImage(container);
            const cx = Math.floor(graph.area.center);
            const upper = colorAt(pixels, 56, cx - 25);
            const lower = colorAt(pixels, 56, cx + 25);
            verify(upper.b > upper.r);
            verify(lower.r > lower.b);
            verify(colorAt(pixels, 56, cx - 12).r > upper.r);
            verify(colorAt(pixels, 56, cx + 12).b > lower.b);
            for (let x = 55; x < 65; ++x) {
                compare(colorAt(pixels, x, cx - 25), upper);
                compare(colorAt(pixels, x, cx + 25), lower);
            }
            const white = Qt.color("white");
            compare(colorAt(pixels, 56, Math.floor(graph.area.top + 8)), white);
            compare(colorAt(pixels, 56, Math.floor(graph.area.bottom - 8)), white);
            compare(colorAt(pixels, Math.floor(graph.area.right - 4), cx - 25), upper);
            compare(colorAt(pixels, Math.floor(graph.area.right - 4), cx + 25), lower);
            compare(colorAt(pixels, 57, cx - 4), white);
            compare(colorAt(pixels, 57, cx + 4), white);

            const swatch = findChild(frame.widget, "legendSwatch:sim:0");
            compare(swatch.border.color, Qt.color(frame.history.byId["sim:0"].appearance.color));
            frame.history.customizations = '{"sim:0":{"color":"#c03040","infillColor":"#308030","opacity":0}}';
            compare(swatch.border.color, Qt.color("#c03040"));
            compare(swatch.color, Qt.alpha(Qt.color("#308030"), frame.style.fillOpacity));
            tryVerify(() => {
                const updated = grabImage(container);
                const fill = colorAt(updated, 56, cx - 25);
                const line = colorAt(updated, 56, Math.floor(graph.area.upper - graph.area.amplitude * 0.55));
                return fill.g > fill.r && fill.g > fill.b && line.r > line.g && line.r > line.b;
            });
            compare(colorAt(grabImage(container), 56, cx + 25), lower);
        }

        function test_timeLabels() {
            const frame = createTemporaryObject(fixture, container, { width: 240, height: 120 });
            const oldest = findChild(frame.widget, "oldestTimeLabel");
            const middle = findChild(frame.widget, "middleTimeLabel");
            const newest = findChild(frame.widget, "newestTimeLabel");
            verify(oldest.visible && newest.visible);
            tryVerify(() => middle.visible);
            compare(oldest.text, "−1 min");
            compare(middle.text, "−30 s");
            compare(newest.text, "Now");
            const graph = findChild(frame.widget, "graph");
            fuzzyCompare(newest.x + newest.width - oldest.x, graph.area.right - graph.area.x, 0.01);
            frame.history.historyMs = 600000;
            compare(oldest.text, "−10 min");
            compare(middle.text, "−5 min");
            frame.history.historyMs = 123000;
            compare(oldest.text, "−2 min 3 s");
            compare(middle.text, "−1 min %1 s".arg((1.5).toLocaleString(Qt.locale(), "f", 1)));
            frame.style.showLabels = false;
            verify(!oldest.visible && !middle.visible && !newest.visible);
        }
    }
}
