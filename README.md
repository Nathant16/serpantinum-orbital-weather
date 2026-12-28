# Orbital weather

[Russian instructions](README.ru.md)

A plugin for [Serpantinum](https://github.com/ilyamiro/serpantinum) that brings
back the orbital hourly weather ring in the calendar dashboard, while keeping
the current weather panel on the right (the day strip with temperature ranges
and the Wind / Humid / Rain / Feels cards).

![Orbital weather](preview.png)

## What it restores

In **Serpantinum 2.5.0** the calendar popup had a dashed elliptical orbit in the
centre with eight hourly weather cards around the clock. Commit
[`a4827d44`](https://github.com/ilyamiro/serpantinum/commit/a4827d44c95f411b35339e36a8557f7f35a6a30d)
("feat(dashboard): rework calendar into a bar-attached dashboard with spring
reveal shared by launcher, clipboard and dock", 2026-11-10, first shipped in
**2.5.1**) replaced that orbit with the solar arc and the curved hourly strip.

This plugin watches the built-in calendar surface (`DashboardController`), puts
it away before it paints and shows the same dashboard with:

- **left** — the current calendar: month navigation, today jump and day grid;
- **centre** — the restored orbital ring from 2.5.0: dashed ellipse, clock and
  date, eight hourly forecast cards with the 3D depth scaling, current-hour
  highlight, gentle wobble and continuous rotation for other days;
- **right** — the current weather panel, unchanged: day strip with temperature
  ranges, large temperature, place and description, and the four
  Wind / Humid / Rain / Feels cards;
- **background** — the Selion-dots style ambient effects: slowly drifting
  translucent colour blobs and a large faint current-weather icon.
- The panel joins the bar by the same rules as Serpantinum's built-in
  dashboard: solid and fill bars attach flush with flat touching corners and
  bar-end fillets, modular bars keep the standard gap and rounded corners, and
  the panel follows the bar span when the bar is shorter than the panel.

The regular bar clock, weather module and `serpantinum msg toggle calendar` open
it exactly like the built-in dashboard. `Esc` or a click outside fades and
shrinks the panel away smoothly. `←`/`→` switch the forecast day (or the month
when the pointer is over the calendar). Changing the forecast day restores the
2.5.0 spin transition: the old hourly cards wind up, fade and slide out, then
the new day's cards unwind into place with an `OutBack` overshoot while the
weather panel text fades in step. When the date changes on its own (at
midnight), the ring plays the same spin transition back to today's forecast.
Scrolling the mouse wheel over the panel rotates the orbital ring smoothly
(critically damped, with a gentle start); after scrolling stops, it glides back
to its original position slowly and smoothly.

The plugin does not edit any Serpantinum files. Turning it off returns the
stock calendar with the solar arc.

## Requirements

- Serpantinum **2.8.0** or newer with plugin API 1.
- No extra programs, Python modules or network access.

## Install

From the marketplace (after it is listed):

```sh
serpantinum plugin install nathant.orbital-weather
```

Directly from this repository (unchecked):

```sh
serpantinum plugin install Nathant16/serpantinum-orbital-weather
```

For local development:

```sh
git clone https://github.com/Nathant16/serpantinum-orbital-weather.git
cd serpantinum-orbital-weather
serpantinum plugin validate .
serpantinum plugin link .
```

After installing, the plugin needs no extra placement: click the clock or the
weather module on the bar, or run `serpantinum msg toggle calendar`.

## Settings

**Settings → Plugins → Orbital weather**:

- **Gentle wobble** — sway the ring and hourly cards slightly (default on).
- **Spin other days** — rotate the hourly cards around the orbit when another
  forecast day is picked (default on).

## IPC

```sh
serpantinum plugin ipc nathant.orbital-weather status
serpantinum plugin ipc nathant.orbital-weather toggle
serpantinum plugin ipc nathant.orbital-weather open
serpantinum plugin ipc nathant.orbital-weather close
```

## Permissions

- `weather` **Read the current weather** — temperatures, icons and hourly
  forecast from the shell's weather data (`plugin.weather`).
- `location` **Read your approximate location** — the city name shown under the
  temperature (`plugin.location.city`).

If either permission is switched off, the ring and calendar keep working and the
weather values show `--`. The plugin saves no files and makes no network
requests; it only displays the weather the shell already fetched.

## How it works

`OrbitDashboard.qml` is a transparent, click-through layer window. It listens to
`Shell.DashboardController.isVisible`; when the built-in calendar is about to
open it calls `hide()` before the solar arc paints and shows `OrbitPanel.qml`
in its place, sized and positioned like the bar-attached dashboard.

`OrbitPanel.qml` is adapted from Serpantinum 2.8.0's `CalendarPopup.qml` so the
calendar and the right weather panel stay identical to the shell, and
`OrbitCenter.qml` is adapted from the 2.5.0 `CalendarPopup.qml` orbit centre.
The dashed ellipse shader is the shell's `dashed_ellipse.frag` / `.qsb`.

Because it mirrors the 2.8.x calendar layout through the shell's own components
(`qs.reusables`, `qs.calendar`, `qs.bar.faces.christmas`, and the `qs`/`Shell`
singletons), it is tied to Serpantinum 2.8.x. If a future shell update changes
the calendar dashboard, the copied panel may need updating. The plugin asks for
no `exec`, `network`, `ipc` or file access.

## Credits and license

- Plugin code: Copyright (C) 2026 Nathant.
- Contains code adapted from
  [Serpantinum](https://github.com/ilyamiro/serpantinum)
  (`CalendarPopup.qml` and `dashed_ellipse.frag`), Copyright (C) 2026 Illia
  Miroshnichenko.

Licensed under the **GNU Affero General Public License version 3 or later**
(`AGPL-3.0-or-later`). See [LICENSE](LICENSE).
