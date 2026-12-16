# Device Batteries

A macOS desktop widget showing the battery of every device in one place, fed by a small
menu-bar helper, **Batteries Hub**.

Stage 1 (done): Mac + Bluetooth devices (AirPods L/R/Case, keyboards, mice that report a level).
Stage 2 (done): iPhone / iPad via a Shortcuts automation → iCloud Drive — **set up your devices with [docs/phone-setup.md](docs/phone-setup.md)**.
Stage 3: Apple Watch via companion app.

## Install / update
The Mac app is signed with the Apple Development certificate only (no provisioning profile), so it does
**not** expire after 7 days — it stays valid until the certificate does (Sep 2027). To rebuild after changes:

```sh
scripts/rebuild.sh
```

It rebuilds, re-signs, copies the app to `~/Applications` and relaunches it.

## Add the widget
Right-click the desktop → **Edit Widgets…** → search **Device Batteries** → pick small, medium or large.

## Start at login
Click the battery icon in the menu bar → **Open at Login**.

## How it works
- `Packages/BatteryCore` — model, Bluetooth parser, freshness rules, store (`swift test --package-path Packages/BatteryCore`).
- `Hub/` — reads IOKit + `system_profiler` every 60 s, writes `readings.json` to the App Group
  `TEAMID1234.com.example.devicebatteries`, reloads the widget only when something changed (or every 10 min).
- iPhone/iPad files are read every 30 s from anywhere inside `iCloud Drive/Shortcuts/` (up to 3 folders deep) and `iCloud Drive/DeviceBatteries/`; only files containing a battery report are used.
- `Widget/` — reads that file; dims readings older than 1 h and always shows their age.
- Debug log: `/usr/bin/log stream --info --predicate 'subsystem == "com.example.devicebatteries"'`
