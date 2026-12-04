.pragma library

const maximumWindow = 900000;
const maximumSamples = 4096;

function valid(value) {
    return typeof value === "number" && Number.isFinite(value) && value >= 0 && value <= 100;
}

function append(samples, time, value, cadence) {
    const last = samples[samples.length - 1];
    if (last && time < last.time)
        return false;
    const utilization = valid(value) ? value : null;
    if (last && last.value === null && utilization === null)
        return false;
    const sample = { time: time, value: utilization, cadence: cadence };
    if (last && last.time === time && (last.value === null) === (utilization === null))
        samples[samples.length - 1] = sample;
    else
        samples.push(sample);
    prune(samples, time - maximumWindow);
    return true;
}

function prune(samples, cutoff) {
    let discard = Math.max(0, samples.length - maximumSamples);
    // Keep one predecessor only when a valid connecting segment may cross the window edge.
    while (discard + 1 < samples.length && samples[discard + 1].time < cutoff)
        ++discard;
    if (discard < samples.length && samples[discard].time < cutoff
            && (discard + 1 === samples.length || samples[discard].value === null
                || samples[discard + 1].value === null))
        ++discard;
    if (discard)
        samples.splice(0, discard);
}

function canHold(sample, time) {
    return sample?.value != null && time > sample.time && time - sample.time <= sample.cadence;
}

function at(samples, time, holdLatest = false) {
    let lo = 0;
    let hi = samples.length;
    while (lo < hi) {
        const index = (lo + hi) >> 1;
        if (samples[index].time <= time)
            lo = index + 1;
        else
            hi = index;
    }
    const before = samples[lo - 1];
    const after = samples[lo];
    if (before?.value != null && before.time === time)
        return before.value;
    if (holdLatest && !after && canHold(before, time))
        return before.value;
    if (before?.value == null || after?.value == null || after.time - before.time > before.cadence)
        return null;
    return before.value + (after.value - before.value) * (time - before.time) / (after.time - before.time);
}
