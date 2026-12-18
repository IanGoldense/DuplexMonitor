# Horizon architecture

## Package and development layout

| Location | Responsibility |
| --- | --- |
| `package/metadata.json` | Plasma applet identity and discoverability |
| `package/contents/config` | Native configuration categories and typed KConfig XT schema |
| `package/contents/ui/main.qml` | `PlasmoidItem`, native resize hints, theme and settings bindings, provider selection |
| `package/contents/ui/config` | KCM pages and shared form controls |
| `package/contents/ui/*Provider.qml`, `NativeReading.qml`, `lib/Discovery.js` | GPU discovery, telemetry subscriptions, and deterministic simulation |
| `package/contents/ui/GpuStore.qml`, `GpuState.qml`, `lib/History.js` | Per-GPU state and bounded history |
| `package/contents/ui/lib/Preferences.js` | Automatic visual identity, supported styles, and per-device overrides |
| `package/contents/ui/HorizonWidget.qml`, `HorizonGraph.qml`, `GpuLegend.qml` | Native Qt Quick layout, graph, inspection, and legend |
| `package/contents/ui/ProcessSidebar.qml` | Per-resource process rankings, usage bars, and resource selection |
| `package/contents/ui/GraphStyle.qml`, `lib/{Geometry,Paint}.js` | Visual defaults, geometry, clipping, and gradient fills |
| `dev`, `tests`, `scripts`, `docs/previews` | Development runner, telemetry probe, automated tests, package tools, and screenshots |
| `dist` | Installable archive |

## Discovery and receipt

Both providers offer device descriptors and publish timestamped batches of readings through `TelemetryProvider`. The graph and history store consume this contract. The root applet selects the provider with a Loader. Its per-instance history and configuration are scoped to that widget.

`SystemGpuProvider` observes the libksysguard sensor tree and debounces topology and metadata changes. It uses the GPU namespace and the device-container path, rejects aggregate and synthetic regex groups, and subscribes to each device’s direct `usage` leaf. A nested engine leaf can identify a numbered container, while the engine’s value stays separate from utilization. The provider reads the `name` sensor once when available and uses tree metadata or the path when necessary. Configuration discovery reads the tree without opening additional telemetry subscriptions. [KDE GPU sensor definitions](https://github.com/KDE/ksystemstats/blob/v6.8.3/plugins/gpu/GpuDevice.cpp), [libksysguard sensor tree](https://github.com/KDE/libksysguard/blob/v6.8.3/sensors/SensorTreeModel.cpp)

A one-sensor `SensorDataModel` consumes the raw `Value` role on real data change events, including repeated constant values. That model exposes raw invalid values separately from numeric zero. Sensor reads never run in a polling subprocess. Each provider applies the requested interval independently and batches readings delivered in one turn of the Qt event loop under a common receipt timestamp. KDE’s service sets its own cadence. Subscription objects are removed and their sensor lists cleared when a device disappears or the provider is destroyed. [libksysguard data model source](https://github.com/KDE/libksysguard/blob/v6.8.3/sensors/SensorDataModel.cpp)

The store keys each device by its provider-supplied ID. A persistent path is preferred when available. For KDE’s numbered paths, a system metadata fingerprint guards against attaching one GPU’s history to a different model that reuses the slot. Similar GPUs with identical metadata can still collide after a topology reorder. Sort order never changes an existing assignment during enumeration updates. New series occupy the less populated horizon, with reliable classification preferred on initial two-device discovery when supplied. Appearance settings are kept in a typed KConfig string containing a device-ID-to-override map.

## History and missing data

Each entry records a common receipt timestamp, a percentage or null validity marker, and the gap threshold used for connection to the next sample. The renderer and cursor also use that threshold to hold the last reading at the right edge between reports from a live sensor. A valid zero sits on the inner baseline. Unavailable readings are stored as gaps. When an active sensor stops updating, the store marks it stale after the configured timeout. The automatic timeout is three times the larger of requested interval and advertised cadence, with a three-second minimum for native sensors because actual GPU reporting intervals may exceed the advertised cadence. A device with no utilization sensor starts unsupported. A newly subscribed sensor starts waiting and can become unavailable when it returns no reports.

Removed devices retain their traces while valid points remain in the selected history window. A removed entry with no visible samples lingers for at least three seconds, then expires. Buffers discard expired samples and retain one predecessor where a segment can cross the left edge. The hard cap is 4,096 entries per GPU with a maximum history setting of 900 seconds. Increasing the range lets additional history accumulate from that point. The receipt clock is shared wall-clock time. A long pause leaves a gap, and a backwards clock correction resets the live history to preserve ordering. Older traces are never extended through suspend or missing minutes.

## Rendering and appearance

The plotting rectangle is symmetric. Inner baselines sit on either side of the centered time axis, at an 8 logical-pixel half-clearance by default. Each horizon’s available amplitude is half the plotting height minus the clearance. A utilization of 100% reaches its outer edge. Both horizons represent positive percentages. The plot and history window end at the right edge of the graph area. The Processes sidebar takes up space to its right when visible. Time ticks map to the actual history range with density chosen from second-based intervals.

The renderer creates angular segments for each GPU, clips filled polygons and outlines to the plotting bounds, then draws the common axis, ticks, and border. Dense traces can retain the first, last, minimum, and maximum per logical horizontal pixel. Each trace uses the automatic palette or a saved line color. The infill follows the line color unless a separate color is set. Canvas paints each fill with a vertical gradient that fades to transparent at the horizon's inner baseline. It paints all fills before drawing the lines and reduces fill opacity when multiple series share a horizon. The hover cursor and labels are Qt Quick items and can move without repainting Canvas.

Qt Quick Canvas draws the waveform polygons, clipping, and shared center axis in a single ordered pass. Canvas performance for the default scroll mode is recorded in [TESTING.md](TESTING.md). [Qt Quick Canvas](https://doc.qt.io/qt-6/qml-qtquick-canvas.html), [Qt Quick Context2D](https://doc.qt.io/qt-6/qml-qtquick-context2d.html)

The applet uses theme foreground and background by default, with thin waveform outlines and a system monospace font. At 480 × 240 logical pixels it fits two legend columns. At small dimensions it limits the legend to a scrollable row and elides long GPU names. Time labels align to the history bounds, and the midpoint appears when its text fits between the two endpoint labels. Scrolling advances on telemetry and clock ticks by default. Optional smooth scrolling uses a capped timer while visible. Hiding the widget suspends graph repaint requests while retaining data collection.

## Processes sidebar

In live mode, `HorizonWidget` loads the sidebar when **Show top processes** is enabled and shows it at widths of at least 440 logical pixels. `ProcessSidebar` uses libksysguard’s flat `ProcessDataModel`. The **Resources** checklist exposes the available attributes for CPU (`usage`), RAM (`vmRSS`), and GPU (`gpu_usage`). The applet persists checked attributes per widget in the `processMetrics` KConfig string list, which defaults to CPU.

The sidebar enables the model and refreshes its rankings every two seconds while it and its window are visible and at least one available resource is selected. Each ranking uses positive numeric readings, sorts them by usage, and keeps the first eight rows. The bars use the model’s total RAM for memory and 100% for CPU and GPU. Bar width is capped at the available space. Row labels use the model’s formatted readings, which preserve CPU usage above 100%.
