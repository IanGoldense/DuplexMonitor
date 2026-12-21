# Testing Horizon

## Checks executed

Development host was CachyOS Linux with Plasma, KSystemStats, and libksysguard 6.8.3, KDE Frameworks 6.32.0, and Qt 6.12.1.

| Check | Result |
| --- | --- |
| Qt Quick Test with the offscreen software backend, at 1×, 1.25×, and 2× | 33 passes, zero failures at each scale |
| Qt 6 `qmllint` on package, development files, and tests | Clean |
| Asset archive and native package commands | Built and installed, inspected, upgraded, and removed via `kpackagetool6` with isolated XDG directories |
| Plasma Windowed | Loaded the installed archive offscreen and in a private KWin Wayland compositor. The KCM pages were exercised separately with Qt Quick Test. |
| Live KSystemStats | Two devices supplied valid usage readings on independent sensor paths. In the two-provider probe, both sensors continued reporting to the remaining provider after the peer was removed. |
| Widget tests | Check both gradient directions, independent line and infill colors, the center gap, right-edge layout, live traces between reports (including slower native GPU updates), widget labels, legend order, and time labels at different history lengths. The process cases exercise responsive visibility, checkbox selection, usage bar sizing, and GPU-matched colors. |
| Visual review | Inspected the refreshed Processes sidebar and Resources checklist, custom label and transparent background layout, and Appearance configuration page alongside the light, overlap, and compact graph layouts. |

Plasma’s KCM page stack emitted a temporary scene-placement warning while creating the initial Monitoring page. The native smoke script retains that line in the log and checks for other Horizon QML diagnostics. See the [upstream Kirigami report](https://bugs.kde.org/show_bug.cgi?id=501674).

```sh
scripts/test
QT_SCALE_FACTOR=1.25 scripts/test
QT_SCALE_FACTOR=2 scripts/test
scripts/lint
scripts/package
scripts/check-plasma
scripts/check-plasma --wayland
```

The integrated check uses a private D-Bus session and temporary XDG directories. It opens the installed widget in Plasma Windowed, requests its settings dialog, removes the package from the temporary directory, and probes live readings. The Wayland option requires `kwin_wayland` with virtual output support. On a machine without valid GPU readings the probe exits with status 2.

## Visual cases

| Capture | Scenario |
| --- | --- |
| [Dark, with Processes](docs/previews/processes-dark.png) | 920 × 400 logical pixels, two GPU traces and color-coded CPU, RAM, and GPU rankings |
| [Resources checklist](docs/previews/resources-dark.png) | Same layout with CPU, RAM, and GPU checked |
| [Transparent, with custom label](docs/previews/transparent-dark.png) | 880 × 300 logical pixels, background disabled over a desktop-style backdrop, with the sidebar hidden |
| [Appearance settings](docs/previews/appearance-light.png) | 640 × 552 logical pixels, custom widget label, color pickers, and background visibility control |
| [Light, wide](docs/previews/instrument-light.png) | 880 × 400 logical pixels, two color-coded horizons |
| [Dark, narrow](docs/previews/overlap-dark.png) | 260 × 500 logical pixels at 1.25× scaling, six overlapping series |
| [Compact](docs/previews/compact-gaps.png) | 240 × 120 logical pixels, four GPUs, missing and unsupported telemetry, scrollable legend |
| [Package screenshot](package/contents/screenshot.png) | 256 × 192 logical pixels, two GPU traces in the compact dark layout |

The dark Processes, checklist, and transparent captures use the applet’s QML components in their live layouts with seeded GPU traces and sample process rows where shown. The Appearance capture uses the current configuration page. The package screenshot also uses seeded GPU traces. Use `scripts/preview` to capture graph scenarios in simulation mode, which hides the sidebar.

```sh
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software scripts/preview \
  --width 880 --height 400 --capture "$PWD/instrument.png"
```

Use `--scenario` with the zero-based index of the preview dropdown. **Instrument** is 0, **Overlap** is 8, **Missing / recovery** is 9, **Stale** is 10, **Discovery / removal** is 14, and **Manual** is 15. The count control accepts 0–32 simulated GPUs. The live model has no fixed device count limit.

## Rendering measurements

These standalone simulator measurements predate gradient fills and the Processes sidebar. They use Qt Quick’s offscreen software backend with full 60-second traces. Canvas timings cover the individual paint handler and use millisecond-resolution timestamps. Approximate process CPU is user plus system time divided by wall time, as a percentage of one logical core. The CPU figure includes the runner and Qt Quick window rendering.

| Preview | Paints in 10 seconds | Mean Canvas time | Maximum | Process CPU |
| --- | --- | --- | --- | --- |
| 480 × 240, two GPUs, default scroll | 12 | 0.92 ms | 1 ms | 1.5% |
| 1600 × 900, eight GPUs, default scroll | 12 | 1.92 ms | 3 ms | 3.8% |
| 1600 × 900, eight GPUs, smooth scroll at 12 FPS | 131 | 1.76 ms | 4 ms | 29.1% |

A separate 65-second run at 480 × 240 with two GPUs kept sampled resident memory between 85,636 and 85,704 KiB from second 5 to second 63. The automated history test also verifies the fixed per-device sample cap. These measurements characterize the software simulation preview. GPU utilization overhead, hardware-accelerated texture upload cost, and gaming workloads remain unmeasured. The default step scroll avoids the measured large-preview cost of optional smooth scrolling.

```sh
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_FORCE_STDERR_LOGGING=1 \
  scripts/preview --width 1600 --height 900 --count 8 --scenario 8 --profile 10
```

## Manual desktop checks still open

- Add Horizon from Plasma’s widget picker, resize it in desktop edit mode, and confirm the minimum and preferred sizes on your wallpaper and scale factor. Check the legend scrollbar with more than four simulated GPUs and a narrow size.
- In the native dialog, apply a color, sampling interval, and per-GPU display name. Close and reopen the settings and verify they survive a normal session restart. Use Apply and Cancel on multiple pages to check the installed shell’s config behavior.
- In a wide live widget, use **Resources** to check CPU and RAM, and GPU if available. Confirm the rankings update and the selection survives a session restart.
- Add two widgets to the desktop and apply different appearances and data sources. Remove one and confirm the other keeps collecting. The live probe exercises two native providers in a single QML process, but interactive shell placement is separate.
- Change the active Plasma theme while both widgets are open. Inspect foreground contrast, swatches, and label legibility at the compositor’s fractional scale.
- Compare live readings with the corresponding per-device **Usage** sensors in KDE System Monitor under normal use. Actual hardware hotplug and suspend/resume require applicable hardware. Simulation and synthetic-clock tests cover the widget’s transition behavior.
