<p align="center"><img src="docs/images/icon.png" width="128" alt="Device Batteries icon"></p>

<h1 align="center">Device Batteries</h1>

<p align="center">One macOS desktop widget for the battery of <b>every</b> device you own —
Mac, iPhone, iPad, Apple Pencil, Apple Watch, AirPods and Bluetooth accessories — styled like Apple's own Batteries widget.</p>

<p align="center">
  <img src="docs/images/small-dark.png" height="190" alt="Small widget">
  <img src="docs/images/medium-dark.png" height="190" alt="Medium widget">
</p>
<p align="center">
  <img src="docs/images/large-dark.png" height="380" alt="Large widget">
  <img src="docs/images/medium-light.png" height="190" alt="Medium widget, light mode">
</p>
<p align="center">
  <img src="docs/images/panel-batteries.png" width="270" alt="Menu bar panel, Batteries page">
  <img src="docs/images/panel-mac.png" width="270" alt="Menu bar panel, This Mac page">
  <img src="docs/images/panel-settings.png" width="270" alt="Menu bar panel, settings">
</p>
<p align="center">
  <img src="docs/images/panel-sound.png" width="270" alt="Menu bar panel, Sound page">
  <img src="docs/images/panel-shortcuts.png" width="270" alt="Menu bar panel, Shortcuts page">
</p>

## Features
- **Desktop widget** in small, medium and large sizes, light and dark mode.
- **Menu bar panel** (the app is called MacExtras) listing every device, with refresh and settings.
- **Can replace the Mac's own battery icon:** same look, optional percentage, and a **This Mac** page in the panel with
  the power source, time until full, a Low Power Mode switch (macOS asks for an administrator) and the apps using
  significant energy. See [Replacing the Mac's battery icon](#replacing-the-macs-battery-icon).
- **Your order:** click ↑↓ in the panel and drag batteries up or down. Small and medium widgets show the first 4, large the first 6.
- **Mac + Bluetooth** (AirPods and their case, keyboards, mice that report a level): updates within about a minute.
- **Left and right earbuds** are both listed in the panel and large widget, whenever macOS reports them. The ring shows the
  lower one.
- **Choose how often to check** devices and Low Power Mode, with a warning when a choice uses more battery.
- **iPhone, iPad, Apple Watch** over Wi-Fi, while they're on the same network as your Mac — no iOS app to install.
- **Apple Pencil** through its iPad, about every 10 minutes by default.
- **Colours like Apple's:** green, yellow in Low Power Mode, red at 20 % and below.
- **Notifications** for every battery in the list, each with its own switch: when it's low (10, 20 or 30 %) and when it's
  fully charged. Once per charge, and earbuds and Apple Pencil topping up from above 80 % don't count.
- **⚡ while charging,** including AirPods and their case separately.
- **Honest data:** readings older than 15 minutes show their age; older than an hour are dimmed. Devices that
  stop answering keep their last level for up to a week.
- **Light on resources:** measured at under 1 % of one CPU core and about 40 MB memory with the default settings; the widget
  only reloads when something it shows changes.

### Extras
Both are off until you turn them on in the panel's settings, under **Pages**.

- **Sound:** a volume slider for each app that plays sound, the speakers each one plays on (with more than one connected), and a list of speakers and microphones to choose from. Sort them
  under gear → **Sound**; with **Switch Automatically** on there, the top connected one is used when something is connected or disconnected, so AirPods don't take over
  the Mac's microphone (which lowers their sound quality).
- **Shortcuts:** Windows habits, each with its own switch. ⌃⌥ (Control + Option) stands in for the Windows key.

| Keys | What it does |
|---|---|
| ⌘X, then ⌘V | Move files in Finder. Nothing moves until you paste |
| Enter / F2 / Delete | Open / rename / move to the Trash in Finder (F2 is fn+F2 on most Mac keyboards) |
| ⌃⌥ ← → ↑ ↓ | Snap a window to a half or quarter, fill the screen, restore, minimize |
| ⌃⌥E, ⌃⌥D, ⌃⌥L | Open Finder, show the desktop, lock the screen |
| ⌃⌥⇧S, ⌃⇧Esc | Copy part of the screen, open Activity Monitor |

While you rename, search or use a dialog, keys work as usual. The ⌃⌥ shortcuts and ⌃⇧Esc pause while VoiceOver is on,
because it uses the same keys.

## Requirements
- macOS 15 or later (built and tested on macOS 27)
- Xcode 16 or later, signed in with any Apple ID — a **free** account works
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- For iPhone/iPad/Watch: `brew install libimobiledevice`, and a cable for the first connection

> Why no download? Distributing a ready-made Mac app needs a paid Apple Developer ID and notarization.
> Building it yourself takes a couple of minutes and only needs a free Apple ID.

## Install
Using an AI coding assistant? Ask it to follow [AGENTS.md](AGENTS.md).

1. **Apple ID in Xcode:** Xcode → Settings → Accounts → **+** → Apple ID. Select your team →
   **Manage Certificates…** → **+** → **Apple Development** (once).
2. **Build and install:**
   ```sh
   brew install xcodegen
   git clone https://github.com/dhruvil1808/DeviceBatteries.git
   cd DeviceBatteries
   scripts/rebuild.sh
   ```
   The script detects your team, builds the app, installs it to `~/Applications/MacExtras.app` and starts it.
   An older `BatteriesHub.app` (its former name) is replaced.
   A battery icon appears in the menu bar.
3. **Add the widget:** right-click the desktop → **Edit Widgets…** → search **Device Batteries** → pick a size.
4. **Start at login:** click the menu bar battery icon → the gear → turn on **Open at Login**.
5. **Sound and Shortcuts (optional):** gear → **Pages**. Shortcuts need a permission: open the **Shortcuts** page →
   **Open Privacy Settings…** → turn on MacExtras, or add it with **+**. For app volumes, macOS asks the first time you lower one.
6. **iPhone, iPad and Watch:** follow **[docs/device-setup.md](docs/device-setup.md)** (about 2 minutes).

### Replacing the Mac's battery icon
The menu bar icon follows your Mac's battery and is drawn like the one in macOS 27.

1. Click it → the gear → turn on **Open at Login**, so it's there after a restart. Under **Batteries** there, **Show Percentage** and
   **Show Energy Mode** work like Apple's options of the same name.
2. Hide Apple's icon: on macOS 26 or later, System Settings → **Menu Bar** → turn off **Battery**. On macOS 15 it's under
   System Settings → **Control Center**.

What Apple's menu has and this doesn't: charge limit details and **Charge to Full Now**. macOS asks for an administrator
each time you use the Low Power Mode switch. The list of apps using significant energy has its own cut-off, so it can
differ from Apple's.

### Optional settings
Create a `config.env` file in the project folder (it's git-ignored) to pin your own values:
```sh
TEAM_ID=ABCDE12345                       # your team id (default: read from your certificate)
BUNDLE_PREFIX=com.yourname.devicebatteries  # default: com.devicebatteries.<team id>
```

### Updating and signing
The Mac app is signed with your Apple Development certificate and has no provisioning profile, so it
**doesn't expire after 7 days** — it stays valid as long as that certificate (usually one year). Run
`scripts/rebuild.sh` after pulling changes or when the certificate is renewed; it prints the expiry date.

## How it works
| Source | How | Freshness |
|---|---|---|
| Mac | IOKit power-source notifications | live |
| Apps using significant energy | `top`, adding up each app's processes | every 10–15 s, only while the This Mac page is open |
| AirPods, keyboards, mice | `system_profiler SPBluetoothDataType -json` + IOKit accessory power sources, every minute by default | ~1 min (last known level when disconnected) |
| iPhone, iPad, Watch | [libimobiledevice](https://libimobiledevice.org) over Wi-Fi or USB; looks for devices every 15 s, reads each once a minute by default; the Watch is read through its iPhone. Low Power Mode and Apple Pencil come from the device's log, every 10 min by default | whenever the device answers (locked phones answer now and then) |

- `Packages/BatteryCore` — data model, parsers, freshness and merge rules (unit-tested: `swift test --package-path Packages/BatteryCore`).
- `Packages/ExtrasCore` — rules for shortcuts, window snapping and device order (`swift test --package-path Packages/ExtrasCore`).
- `Hub/` — menu bar app: icon, panel and settings; collects readings and writes them to the App Group shared with the widget.
  `Hub/Sound` and `Hub/Shortcuts` hold the extras.
- `DeviceReader/` — small helper that reads iPhones/iPads/Watches over Wi-Fi or USB, in its own process.
- `Widget/` — WidgetKit extension (sandboxed) that only reads the shared file.
- `SharedUI/` — the ring and row views used by both.

## Privacy & security
- Everything stays on your Mac. The app opens no network ports and sends nothing anywhere.
- The Hub runs outside the app sandbox (needed to read Bluetooth info and run its helper), with the hardened runtime enabled.
  The widget is sandboxed.
- Only iPhones and iPads that already trust this Mac are contacted, and they're only asked for name, model and battery.
- iOS doesn't answer questions about Low Power Mode, so every 10 minutes by default the app listens to the log of the device's
  home screen process for up to 45 seconds. It keeps only device names, on/off and an Apple Pencil's
  battery, and discards everything else.
  You can change how often, or turn it off, in the panel's settings.
- The `DeviceReader` helper may load Homebrew's libimobiledevice, so library validation is off for that helper only.
- Switching the Mac's Low Power Mode runs `pmset` through macOS's own administrator window. The app never sees your password.
- **Shortcuts** only compares keys with the list above; nothing you type is saved or logged. **Sound** from an app whose volume
  you lowered passes through this app on its way to the speakers and is never recorded.
- Device names and levels appear in the Mac's own system log, for troubleshooting.

## Troubleshooting
- **Widget says "Open MacExtras":** start the app from `~/Applications`; check the menu bar icon.
- **A phone or Watch doesn't appear:** see the troubleshooting section in [docs/device-setup.md](docs/device-setup.md).
- **Debug log:** `/usr/bin/log stream --info --predicate 'category == "hub"'`
- **No Low Power Mode switch on the This Mac page:** open the gear → **Batteries** and set **Show Energy Mode** to **Always**.
- **No battery notifications:** turn them on in the panel's settings, and allow notifications for MacExtras in
  System Settings → **Notifications**. Batteries whose last reading is over 15 minutes old are skipped, and a device with a
  charge limit (such as 80 %) never counts as fully charged.
- **An app's volume slider says "In call":** apps that are using the microphone keep their normal volume
  and speakers. macOS turns down all
  other sound during a call, and sound played through this app would count as that.
- **An app is loud for a moment when it starts playing:** its lowered volume applies a fraction of a second later.
- **Keyboard/mouse missing:** check that `pmset -g accps` lists it; some accessories don't report a battery level to macOS.
- **A device is in the panel but not the widget:** click ↑↓ in the panel and drag it higher.

## License
[MIT](LICENSE)
