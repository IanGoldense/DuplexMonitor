.pragma library
.import "Geometry.js" as Geometry

const dashes = [[], [6, 3], [1, 3], [6, 2, 1, 2]];

function line(ctx, x0, y0, x1, y1) {
    ctx.moveTo(x0, y0);
    ctx.lineTo(x1, y1);
}

function draw(ctx, area, devices, end, duration, style) {
    const counts = [0, 0];
    const layers = [];
    for (const device of devices) {
        const appearance = device.appearance;
        if (!appearance)
            continue;
        const horizon = appearance.horizon;
        const segments = Geometry.segments(device.history, end, duration, area, horizon, device.status === "live");
        if (!segments.length)
            continue;
        ++counts[horizon];
        layers.push({ horizon: horizon, appearance: appearance, segments: segments });
    }

    ctx.save();
    ctx.beginPath();
    ctx.rect(area.x, area.top, area.right - area.x, area.bottom - area.top);
    ctx.clip();
    for (const layer of layers) {
        const opacity = style.fillOpacity / Math.sqrt(counts[layer.horizon]);
        if (opacity <= 0)
            continue;
        const upper = layer.horizon === 0;
        const baseline = upper ? area.upper : area.lower;
        ctx.beginPath();
        for (const segment of layer.segments) {
            if (segment.length < 2)
                continue;
            const first = segment[0];
            const last = segment[segment.length - 1];
            ctx.moveTo(first.x, baseline);
            for (const point of segment)
                ctx.lineTo(point.x, point.y);
            ctx.lineTo(last.x, baseline);
            ctx.closePath();
        }
        const gradient = ctx.createLinearGradient(0, upper ? area.top : area.bottom, 0, baseline);
        const ink = Qt.color(layer.appearance.infillColor);
        gradient.addColorStop(0, ink);
        gradient.addColorStop(1, Qt.alpha(ink, 0));
        ctx.fillStyle = gradient;
        ctx.globalAlpha = opacity;
        ctx.fill();
    }
    ctx.globalAlpha = 1;
    ctx.lineWidth = style.waveWidth;
    ctx.lineJoin = "round";
    for (const layer of layers) {
        ctx.beginPath();
        for (const segment of layer.segments) {
            const first = segment[0];
            ctx.moveTo(first.x, first.y);
            if (segment.length === 1) {
                ctx.lineTo(first.x, first.y + (layer.horizon === 0 ? 1 : -1));
                continue;
            }
            for (let i = 1; i < segment.length; ++i)
                ctx.lineTo(segment[i].x, segment[i].y);
        }
        ctx.strokeStyle = layer.appearance.color;
        ctx.setLineDash(dashes[layer.appearance.outline]);
        ctx.stroke();
    }
    ctx.restore();

    ctx.beginPath();
    ctx.strokeStyle = style.foreground;
    ctx.lineWidth = style.axisWidth;
    line(ctx, area.x, area.center, area.right, area.center);
    ctx.stroke();

    if (style.showMajor || style.showMinor) {
        const ticks = Geometry.ticks(duration, area.right - area.x);
        const step = style.showMinor ? ticks.minor : ticks.major;
        const spacing = (area.right - area.x) / duration;
        ctx.beginPath();
        ctx.lineWidth = 1;
        for (let age = 0; age <= duration; age += step) {
            const major = age % ticks.major === 0;
            const span = Math.min((area.lower - area.center) - 1, major && style.showMajor ? 6 : 3);
            if (span <= 0)
                continue;
            const x = area.right - age * spacing;
            line(ctx, x, area.center - span, x, area.center + span);
        }
        ctx.stroke();
    }
    if (style.showBorder) {
        ctx.lineWidth = style.borderWidth;
        ctx.strokeRect(area.x, area.top, area.right - area.x, area.bottom - area.top);
    }
}
