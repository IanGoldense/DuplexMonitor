.pragma library

function describe(count, scenario, tick) {
    const devices = [];
    const phase = ((tick % 36) + 36) % 36;
    for (let i = 0; i < count; ++i) {
        if (scenario === 14 && i === count - 1 && (phase < 5 || (phase >= 20 && phase < 28)))
            continue;
        const id = "sim:" + i;
        const name = scenario === 11 ? "Simulation GPU" : scenario === 12
              ? "Simulation GPU " + (i + 1) + " · High Performance Graphics Adapter"
              : i === 0 ? "Discrete GPU" : i === 1 ? "Integrated GPU" : "GPU " + (i + 1);
        devices.push({ id: id, name: name, kind: i === 0 ? "discrete" : i === 1 ? "integrated" : "",
                       sensor: scenario === 9 && i === 2 ? "" : id + "/usage", index: i });
    }
    if (scenario === 13 && Math.floor(tick / 5) % 2)
        devices.reverse();
    return devices;
}

function noise(tick, index) {
    let hash = Math.imul(tick + 809, 0x45d9f3b) ^ Math.imul(index + 127, 0x119de1f3);
    hash = Math.imul(hash ^ (hash >>> 16), 0x45d9f3b);
    return ((hash ^ (hash >>> 16)) >>> 0) / 4294967296;
}

function reading(scenario, tick, index, manual) {
    const n = noise(tick, index);
    const phase = ((tick % 36) + 36) % 36;
    switch (scenario) {
    case 0: {
        const cycles = index % 2 ? [19, 27, 0, 49, 65, 78, 29, 62, 0, 12, 60, 66]
                                 : [18, 0, 29, 56, 76, 14, 67, 39, 24, 14, 73, 49];
        const step = ((Math.floor(tick / (index % 2 ? 4 : 5)) + index) % 12 + 12) % 12;
        const level = cycles[step];
        return level === 0 ? 0 : Math.min(100, Math.round(level + (n - 0.5) * (step % 4 === 0 ? 8 : 35)));
    }
    case 2: return 0;
    case 3: return index === 0 ? 72 + Math.floor(n * 25) : 0;
    case 4: return (index * 25 + 25) % 101;
    case 5: return ((((tick + index * 9) % 40) + 40) % 40) * 100 / 39;
    case 6: return (tick + index * 3) % 11 === 0 ? 100 : Math.floor(n * 16);
    case 7: return Math.floor((tick + index) / 4) % 2 === 0 ? 86 : 14;
    case 8: return Math.round(57 + 21 * Math.sin(tick / 4 + index * 0.7) + n * 15);
    case 9:
        if (index === 0 && phase >= 9 && phase < 19)
            return null;
        break;
    case 10:
        if (index === 0 && phase >= 10 && phase < 24)
            return undefined;
        break;
    case 15: return manual;
    }
    return Math.round(24 + 24 * Math.sin(tick / (3 + index % 5) + index * 2) + n * 49);
}

function packet(devices, scenario, tick, cadence, controls) {
    const result = [];
    for (const device of devices) {
        if (!device.sensor)
            continue;
        const setting = controls[device.id] ?? {};
        const value = setting.state === 2 ? undefined : setting.state === 1 ? null
              : reading(scenario, tick, device.index, Number.isFinite(setting.utilization) ? setting.utilization : 50);
        if (value !== undefined)
            result.push({ id: device.id, value: value, cadence: cadence });
    }
    return result;
}
