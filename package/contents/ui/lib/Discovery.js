.pragma library

function devicesFromLeaves(leaves, previousByPath = {}) {
    const devices = Object.create(null);
    const aggregates = ["all", "aggregate", "total", "summary"];
    for (const leaf of leaves) {
        const parts = leaf.id.split("/");
        if (parts.length < 3 || parts[0] !== "gpu")
            continue;
        const container = parts[1];
        // SensorTreeModel also synthesizes regex groups such as gpu\d+.
        const numbered = /^gpu\d+$/.test(container);
        if (!/^[a-z0-9_.:-]+$/i.test(container) || aggregates.includes(container.toLowerCase())
                || /^engines?([_.-]?\d+)?$/i.test(container) || (parts.length > 3 && !numbered))
            continue;
        const path = "gpu/" + container;
        if (!devices[path]) {
            devices[path] = { path: path, nameSensor: "", sensor: "", metadataName: "", usageName: "" };
        }
        const descriptor = devices[path];
        if (parts.length === 3 && parts[2] === "name") {
            descriptor.nameSensor = leaf.id;
            descriptor.metadataName = leaf.label;
        } else if (parts.length === 3 && parts[2] === "usage") {
            descriptor.sensor = leaf.id;
            descriptor.usageName = leaf.label;
        }
    }
    return Object.keys(devices).sort().map(path => {
        const device = devices[path];
        const previous = previousByPath[path];
        const numbered = /^gpu\d+$/.test(path.slice(4));
        // Prefer the device name metadata. Keep a known name when its sensor
        // temporarily drops out. A new reported name can indicate slot reuse.
        device.metadataName = device.metadataName || previous?.metadataName || "";
        device.usageName = device.usageName || previous?.usageName || "";
        device.id = "kde:" + path + (numbered ? ":" + (device.metadataName || device.usageName) : "");
        device.name = device.metadataName || device.usageName || path.slice(4);
        return device;
    });
}
