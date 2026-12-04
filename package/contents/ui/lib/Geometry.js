.pragma library
.import "History.js" as History

function plot(width, height, stroke, clearance) {
    const inset = Math.max(0.5, stroke / 2);
    const x = inset;
    const right = Math.max(x + 1, width - inset);
    const top = inset;
    const bottom = Math.max(top + 1, height - inset);
    const center = (top + bottom) / 2;
    const gap = Math.min(clearance, (bottom - top) / 5);
    return {
        x: x, right: right, top: top, bottom: bottom, center: center,
        amplitude: center - top - gap, upper: center - gap, lower: center + gap
    };
}

function xForTime(time, end, duration, area) {
    return area.right + (time - end) / duration * (area.right - area.x);
}

function timeForX(x, end, duration, area) {
    return end + (x - area.right) / (area.right - area.x) * duration;
}

function yForValue(value, horizon, area) {
    const offset = area.amplitude * value / 100;
    return horizon === 0 ? area.upper - offset : area.lower + offset;
}

function ticks(duration, width) {
    const choices = [1, 2, 5, 10, 15, 30, 60, 120, 300, 600];
    const minor = choices.find(seconds => (seconds * 1000 * width / duration) >= 8) ?? 600;
    const major = minor * (minor * 1000 * width / duration < 14 ? 5 : 2);
    return { minor: minor * 1000, major: major * 1000 };
}

function segments(samples, end, duration, area, horizon, holdLatest = false) {
    const start = end - duration;
    const result = [];
    let points = [];
    let last = null;
    for (const sample of samples) {
        if (sample.time > end)
            break;
        if (sample.value === null || (last && sample.time - last.time > last.cadence)) {
            if (points.length)
                result.push(points);
            points = [];
            last = null;
        }
        if (sample.value === null)
            continue;
        if (sample.time >= start) {
            if (!points.length && last && last.time < start) {
                const fraction = (start - last.time) / (sample.time - last.time);
                const value = last.value + (sample.value - last.value) * fraction;
                points.push({ x: area.x, y: yForValue(value, horizon, area) });
            }
            points.push({ x: xForTime(sample.time, end, duration, area),
                          y: yForValue(sample.value, horizon, area) });
        }
        last = sample;
    }
    if (holdLatest && last === samples[samples.length - 1] && History.canHold(last, end)) {
        const y = yForValue(last.value, horizon, area);
        if (!points.length)
            points.push({ x: area.x, y: y });
        points.push({ x: area.right, y: y });
    }
    if (points.length)
        result.push(points);
    return result.map(reduceColumns);
}

function reduceColumns(points) {
    const reduced = [];
    for (let start = 0; start < points.length;) {
        const column = Math.floor(points[start].x);
        let low = start;
        let high = start;
        let end = start + 1;
        while (end < points.length && Math.floor(points[end].x) === column) {
            if (points[end].y < points[low].y)
                low = end;
            if (points[end].y > points[high].y)
                high = end;
            ++end;
        }
        const indices = [start, Math.min(low, high), Math.max(low, high), end - 1];
        let previous = -1;
        for (const index of indices) {
            if (index !== previous)
                reduced.push(points[index]);
            previous = index;
        }
        start = end;
    }
    return reduced;
}
