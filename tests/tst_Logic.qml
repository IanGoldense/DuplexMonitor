import QtQuick
import QtTest
import "../package/contents/ui/lib/Discovery.js" as Discovery
import "../package/contents/ui/lib/Geometry.js" as Geometry
import "../package/contents/ui/lib/History.js" as History
import "../package/contents/ui/lib/Preferences.js" as Preferences
import "../package/contents/ui/lib/Simulation.js" as Simulation

TestCase {
    name: "Logic"

    function test_discovery() {
        const inputs = [
            { id: "gpu/all/usage", label: "Total" },
            { id: "gpu/gpu\\d+/usage", label: "Synthetic regex group" },
            { id: "gpu/gpu0/name", label: "Same Name" },
            { id: "gpu/gpu0/usage", label: "Same Usage" },
            { id: "gpu/gpu0/render/usage", label: "Engine" },
            { id: "gpu/gpu0/usedPercent", label: "VRAM" },
            { id: "gpu/engine0/usage", label: "Aggregate engine" },
            { id: "gpu/gpu99/video/usage", label: "Only an engine exposed" },
            { id: "gpu/gpu1/name", label: "Same Name" },
            { id: "gpu/gpu1/usedVram", label: "VRAM" },
            { id: "gpu/0000:08:00.0/usage", label: "Persistent path" },
            { id: "cpu/cpu0/usage", label: "CPU" }
        ];
        const devices = Discovery.devicesFromLeaves(inputs);
        compare(devices.length, 4);
        compare(devices[3].sensor, "");
        compare(devices[0].id, "kde:gpu/0000:08:00.0");
        compare(devices[1].sensor, "gpu/gpu0/usage");
        compare(devices[2].sensor, "");
        verify(devices[1].id !== devices[2].id);
        const preserved = Discovery.devicesFromLeaves([{ id: "gpu/gpu0/temperature", label: "Temperature" }],
                                                       { "gpu/gpu0": devices[1] });
        compare(preserved[0].id, devices[1].id);
        compare(Discovery.devicesFromLeaves(inputs.reverse()).map(entry => entry.id),
                devices.map(entry => entry.id));
    }

    function test_assignment() {
        const discrete = { id: "z", kind: "discrete" };
        const integrated = { id: "a", kind: "integrated" };
        const first = Preferences.assign([integrated, discrete], {});
        compare(first.z.horizon, 0);
        compare(first.a.horizon, 1);
        const expanded = [discrete, integrated];
        for (let index = 0; index < 39; ++index)
            expanded.push({ id: "additional-" + index });
        const many = Preferences.assign(expanded, first);
        compare(Object.keys(many).length, 41);
        compare(many.z.slot, first.z.slot);
        compare(many.a.slot, first.a.slot);
        compare(new Set(Object.values(many).map(entry => entry.slot)).size, 41);
        compare(Preferences.assign(expanded.slice().reverse(), first), many);
        const upper = Preferences.appearance("z", many.z, {}, false);
        const lower = Preferences.appearance("a", many.a, {}, false);
        compare(upper.color, "#397ec0");
        compare(lower.color, "#c36734");
        compare(upper.infillColor, upper.color);
        compare(lower.infillColor, lower.color);
        compare(Preferences.appearance("a", many.a, { a: { color: "invalid" } }, true).color, lower.color);
        compare(Preferences.appearance("a", many.a, { a: { color: "" } }, false), lower);
        const custom = Preferences.appearance("a", many.a, {
            a: { name: " First ", horizon: 0, pattern: 4, color: "#234567", outline: 2, opacity: 55, infillColor: "#876543" }
        }, true);
        compare(custom, { name: "First", horizon: 1, color: "#234567", outline: 2, infillColor: "#876543" });
        for (const infillColor of ["", "invalid"])
            compare(Preferences.appearance("a", many.a, { a: { color: "#234567", infillColor } }, false).infillColor,
                    "#234567");
    }

    function test_geometry_data() {
        return [{ tag: "minimum", w: 200, h: 74 }, { tag: "wide", w: 1440, h: 170 },
                { tag: "square", w: 320, h: 320 }, { tag: "narrow", w: 220, h: 800 }];
    }

    function test_geometry(data) {
        const area = Geometry.plot(data.w, data.h, 1, 8);
        compare(area.center, data.h / 2);
        compare(Geometry.yForValue(0, 0, area), area.upper);
        compare(Geometry.yForValue(0, 1, area), area.lower);
        compare(Geometry.yForValue(50, 0, area), (area.top + area.upper) / 2);
        compare(Geometry.yForValue(50, 1, area), (area.bottom + area.lower) / 2);
        compare(Geometry.yForValue(100, 0, area), area.top);
        compare(Geometry.yForValue(100, 1, area), area.bottom);
        compare(Geometry.xForTime(30000, 90000, 60000, area), area.x);
        compare(Geometry.xForTime(90000, 90000, 60000, area), area.right);
        compare(Geometry.timeForX(area.right, 90000, 60000, area), 90000);
        const x = Geometry.xForTime(74511, 90000, 60000, area);
        fuzzyCompare(Geometry.timeForX(x, 90000, 60000, area), 74511, 0.01);
        verify(Geometry.ticks(60000, area.right - area.x).minor >= 1000);
    }

    function test_gapsAndExtrema() {
        const area = Geometry.plot(100, 160, 1, 7);
        const data = [];
        History.append(data, 99000, 0, 3000);
        History.append(data, 99300, 65, 3000);
        History.append(data, 99500, 100, 3000);
        History.append(data, 100000, 21, 3000);
        History.append(data, 100200, null, 3000);
        History.append(data, 100300, 55, 3000);
        History.append(data, 105930, 0, 3000);
        const segments = Geometry.segments(data, 106000, 60000, area, 0);
        compare(segments.length, 3);
        verify(segments[0].some(point => point.y === area.top));
        compare(segments[2][0].y, area.upper);
        compare(History.at(data, 100250), null);
        compare(History.at(data, 101000), null);
        compare(History.at(data, 99500), 100);
        fuzzyCompare(History.at(data, 99150), 32.5, 0.001);
    }

    function test_expiryAndClipping() {
        const data = [];
        verify(History.append(data, 1000, 0, 3000));
        verify(!History.append(data, 980, 12, 3000));
        History.append(data, 1200, 100, 3000);
        const area = Geometry.plot(500, 250, 1, 8);
        const clipped = Geometry.segments(data, 2100, 1000, area, 1);
        compare(clipped[0][0].x, area.x);
        compare(clipped[0][0].y, Geometry.yForValue(50, 1, area));
        compare(clipped[0][1].y, area.bottom);
        History.prune(data, 1500);
        compare(data.length, 0);
        for (let index = 0; index < 5000; ++index)
            History.append(data, index, index % 100, 3);
        compare(data.length, History.maximumSamples);
        History.prune(data, 4985);
        compare(data[0].time, 4984);
        compare(data[data.length - 1].time, 4999);
        for (const invalid of [null, undefined, "0", -2, 110, NaN, Infinity])
            verify(!History.valid(invalid));
        verify(History.valid(0));
    }

    function test_liveTail() {
        const area = Geometry.plot(480, 240, 1, 8);
        const samples = [];
        History.append(samples, 1000, 55, 3000);

        const live = Geometry.segments(samples, 2000, 10000, area, 0, true)[0];
        compare(live.length, 2);
        compare(live[1].x, area.right);
        compare(live[1].y, live[0].y);
        compare(History.at(samples, 2000, true), 55);
        compare(History.at(samples, 2000), null);
        compare(Geometry.segments(samples, 2000, 10000, area, 0)[0].length, 1);

        compare(Geometry.segments(samples, 4001, 10000, area, 0, true)[0].length, 1);
        compare(History.at(samples, 4001, true), null);
        History.append(samples, 1500, null, 0);
        compare(Geometry.segments(samples, 2000, 10000, area, 0, true)[0].length, 1);
        compare(History.at(samples, 2000, true), null);
    }

    function test_simulation() {
        compare(Simulation.describe(0, 0, 0).length, 0);
        compare(Simulation.describe(8, 0, 0).length, 8);
        const names = Simulation.describe(2, 11, 1);
        compare(names[0].name, names[1].name);
        verify(names[0].id !== names[1].id);
        compare(Simulation.describe(3, 13, 0)[0].id, Simulation.describe(3, 13, 6)[2].id);
        compare(Simulation.describe(4, 14, 0).length, 3);
        compare(Simulation.describe(4, 14, 8).length, 4);
        compare(Simulation.reading(9, 12, 0, 50), null);
        compare(Simulation.reading(10, 12, 0, 50), undefined);
        compare(Simulation.reading(2, 12, 4, 50), 0);
        compare(Simulation.packet(names, 15, 12, 1000, { "sim:0": { utilization: 83 } })[0].value, 83);
        compare(Simulation.packet(names, 15, 12, 1000, { "sim:0": { state: 2 } }).length, 1);
        compare(Simulation.packet(names, 0, 18, 1000, {}), Simulation.packet(names, 0, 18, 1000, {}));
    }
}
