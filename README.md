# Horizon

Horizon is a native KDE Plasma 6 desktop widget that plots utilization for each GPU exposed by KDE System Monitor and can show the top processes alongside the graph.

![Horizon with blue and orange GPU traces and color-coded CPU, RAM, and GPU process rankings](docs/previews/processes-dark.png)

*Horizon’s live layout at 920 × 400 logical pixels, rendered with sample GPU and process readings.*

## Features

- Two independently scaled 0–100% horizons on a shared rolling timeline, with gradient fills and a separate trace and legend entry for each GPU.
- Ranked CPU, RAM, and GPU process lists, with usage bars that follow the color of the corresponding GPU when KDE can identify it.
- Custom widget labels, optional widget backgrounds, adjustable opacity, and color pickers for foreground, background, and individual GPU colors.
- Responsive layout, hover inspection of historical readings, configurable history and sampling intervals, and optional smooth scrolling.
- Automatic handling of missing readings, device discovery and removal, and slower GPU telemetry reporting.

## Install and use

Horizon requires Plasma 6, Qt 6 Quick and Quick Controls, KDE Kirigami and KCMUtils, and the KSystemStats daemon with its GPU plugin. The libksysguard QML modules must provide `org.kde.ksysguard.sensors` and `org.kde.ksysguard.process`. Package names vary by distribution. A typical Plasma installation with System Monitor already has the runtime components. Horizon itself is QML and JavaScript and needs no compilation or Python runtime.

Use the [Horizon 0.2.0 package](dist/org.horizon.gpumonitor-0.2.0.plasmoid) and run the applicable command from the project directory as your normal user.

```sh
kpackagetool6 --type Plasma/Applet --install dist/org.horizon.gpumonitor-0.2.0.plasmoid
kpackagetool6 --type Plasma/Applet --upgrade dist/org.horizon.gpumonitor-0.2.0.plasmoid
kpackagetool6 --type Plasma/Applet --remove org.horizon.gpumonitor
```

After installation, open Plasma’s desktop edit mode, choose **Add Widgets**, and add **Horizon**. Use Plasma’s resize handles to change the width and height. The initial graph collects a 60-second window with a requested interval of 1 second. Real samples enter at the right edge of the time range and accumulate from startup.

After upgrading a widget already on the desktop, run `systemctl --user restart plasma-plasmashell.service` to reload it.

The x-axis labels show the age of the oldest edge, the midpoint when space allows, and **Now**. Hover over the graph to see the values at an earlier time. Hover over a legend entry to see the full name, horizon, availability, and device identity. Scroll the legend when the available height limits the number of visible rows.

The **Processes** sidebar appears in live mode at widths of at least 440 logical pixels. CPU is selected by default. Use the **Resources** checkboxes to choose which rankings to show. The checklist offers CPU and RAM, plus GPU when KDE exposes per-process GPU usage. Each selected resource gets a section with up to eight ranked processes. Horizon saves the selection for each widget. Scroll the sidebar to see more rows.

![Resources checklist with CPU, RAM, and GPU selected](docs/previews/resources-dark.png)

A full bar represents one logical CPU, all physical RAM, or 100% GPU usage. CPU readings above 100% keep their numeric value. When a process reports GPU activity or GPU memory use and Horizon can uniquely match that GPU to a graph trace, its usage bars use the trace's line color across all selected resources. Other processes use the neutral foreground color. Hover over a row to see its PID, matched GPU name when available, and its percentage of total RAM in the RAM section. To hide the sidebar, turn off **Show top processes** under **Configure Horizon → Monitoring**.

The automatic stale timeout gives native GPU sensors at least three seconds to report, accommodating drivers that update more slowly than their advertised cadence. Adjust the history window, requested sampling interval, and stale timeout under **Monitoring**.

## Customize the widget

Right-click the widget and open **Configure Horizon → Appearance**. Set **Widget label** to give the widget a custom title, or clear the field to hide it. Turn off **Show widget background** for a transparent dashboard layout. The background defaults to 50% opacity when enabled. Disable **Follow Plasma theme** to choose custom foreground and background colors with color pickers or `#RRGGBB` values. Adjust the graph fill opacity, border, axis, ticks, and typography on the same page. [Appearance settings preview](docs/previews/appearance-light.png)

![Horizon with the custom label Workstation GPUs and the widget background disabled over a desktop-style backdrop](docs/previews/transparent-dark.png)

*Custom label and transparent widget background with sample telemetry and the Processes sidebar hidden.*

Open **GPU Appearance** to customize each GPU's display name, upper or lower horizon, line style, **Line color**, and **Infill color**. The first two traces default to blue and orange, and each legend swatch shows the trace and infill colors. Clear the line color to use the automatic palette. Clear the infill color to match the line. The infill fades toward the time axis.

More graph layouts are shown in the [light preview](docs/previews/instrument-light.png), [six-GPU overlap preview](docs/previews/overlap-dark.png), and [compact missing-data preview](docs/previews/compact-gaps.png).

## Preview, test, and build

To test simulation in Plasma, enable **Configure Horizon → Development → Use simulation**, choose a scenario and device count, and select **Apply**. The widget labels all simulated telemetry.

The Qt Quick preview uses the same graph, legend, history model, and simulation provider as the widget. Resize the preview window freely or pass an initial size. The toolbar controls scenarios and GPU count, lets you pause or step playback, and opens manual per-device controls. Select **Manual** before editing utilization values. Use **Seed** to fill the history deterministically for inspection. Pass `--cold` to start with an empty history.

```sh
scripts/preview
scripts/preview --width 260 --height 500 --count 6 --scenario 8 --dark
scripts/preview --count 3 --scenario 9 --cold
plasmawindowed org.horizon.gpumonitor
scripts/test
scripts/lint
scripts/package
```

The first three commands run without installing the plasmoid. `plasmawindowed` opens the installed widget. With the optional Plasma SDK, `plasmoidviewer -a "$PWD/package" -l floating -f planar` previews the source package directly. [KDE widget testing documentation](https://develop.kde.org/docs/plasma/widget/testing/)

The preview needs the Qt 6 QML runner. Tests need Qt Quick Test and `qmltestrunner`. Linting needs Qt 6 `qmllint` and the runtime QML modules. The archive builder uses Python 3’s standard library.

## Hardware and identity limits

KSystemStats determines which GPUs and utilization sensors are available. A listed GPU without a usable total-utilization sensor still appears in the legend. A GPU the service never exposes cannot appear in Horizon. Hardware hotplug becomes visible when the service publishes a topology change. Some KSystemStats GPU backends enumerate devices at service startup. [KSystemStats Linux GPU backend](https://github.com/KDE/ksystemstats/blob/v6.8.3/plugins/gpu/LinuxBackend.cpp)

The tested KDE backend exposes numbered GPU paths and names without a serial number or integrated/discrete classification. Horizon uses the path plus a name fingerprint when available and uses deterministic ordering for the default horizons. Renumbering identical GPUs or reinstalling under a different locale may require reapplying a per-GPU override. Use **GPU Appearance** to manually assign horizons or quickly swap them on a two-GPU system.

The packaging script derives the archive filename from the package ID and version. [Package metadata](package/metadata.json)

See [ARCHITECTURE.md](ARCHITECTURE.md) for the implementation and design choices. [TESTING.md](TESTING.md) records the executed checks, render measurements, and manual Plasma desktop checks.

## License

Horizon is licensed under the GNU General Public License, version 3 or later (`GPL-3.0-or-later`). [Full license text](LICENSE).
