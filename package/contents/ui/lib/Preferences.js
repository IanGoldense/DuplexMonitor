.pragma library

const palette = ["#397ec0", "#c36734", "#33896c", "#9572c9", "#ba608e", "#8b802e", "#318a99", "#717a85"];
const outlines = ["Solid", "Dashed", "Dotted", "Dash-dot"];
const scenarios = ["Instrument", "Independent loads", "All idle", "One under load", "Constant",
                   "Ramp", "Spikes", "Alternating", "Overlap", "Missing / recovery", "Stale",
                   "Duplicate names", "Long names", "Reorder", "Discovery / removal", "Manual"];

function decode(json) {
    try {
        const result = JSON.parse(json);
        if (result && typeof result === "object" && !Array.isArray(result))
            return result;
    } catch (_) {
    }
    return {};
}

function color(text) {
    return typeof text === "string" && /^#[a-f0-9]{6}$/i.test(text);
}

function preferredHorizon(device) {
    if (device.kind === "discrete")
        return 0;
    return device.kind === "integrated" ? 1 : -1;
}

function assign(descriptors, previous) {
    const known = Object.assign({}, previous);
    const sorted = descriptors.slice().sort((a, b) => (a.id > b.id) - (a.id < b.id));
    const active = [0, 0];
    for (const device of sorted) {
        if (known[device.id])
            ++active[known[device.id].horizon];
    }
    const used = new Set(Object.values(known).map(entry => entry.slot));
    for (const device of sorted) {
        if (known[device.id])
            continue;
        const preferred = sorted.length === 2 ? preferredHorizon(device) : -1;
        const horizon = preferred >= 0 && active[preferred] === 0 ? preferred
                        : active[0] <= active[1] ? 0 : 1;
        let slot = horizon;
        while (used.has(slot))
            slot += 2;
        used.add(slot);
        ++active[horizon];
        known[device.id] = { horizon: horizon, slot: slot };
    }
    return known;
}

function appearance(id, automatic, overrides, swap) {
    const custom = overrides[id] ?? {};
    const horizon = custom.horizon === 0 || custom.horizon === 1
                  ? custom.horizon : automatic.horizon;
    return {
        name: typeof custom.name === "string" ? custom.name.trim() : "",
        horizon: swap ? 1 - horizon : horizon,
        outline: Number.isInteger(custom.outline) && outlines[custom.outline] ? custom.outline : 0,
        color: color(custom.color) ? custom.color : palette[automatic.slot % palette.length],
        opacity: Number.isFinite(custom.opacity) && custom.opacity >= 0
               ? Math.min(100, custom.opacity) / 100 : 1
    };
}
