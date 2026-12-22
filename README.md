<p align="center"><img src="docs/images/icon.png" width="128" alt="MacExtras icon"></p>

<h1 align="center">MacExtras</h1>

<p align="center">An app in your Mac's notch, and a desktop widget, with things macOS leaves out:<br>
the battery of <b>every</b> device you own, volume and speakers for each app, Windows-style shortcuts,<br>
a window switcher, brightness of your monitors, and a shelf for files.</p>

<p align="center"><a href="https://github.com/dhruvil1808/MacExtras/releases/latest/download/MacExtras.dmg"><b>Download</b></a> ·
<a href="#install">Build it yourself</a></p>

<p align="center"><img src="docs/images/notch-home.png" width="700" alt="Home in the notch: drawings of four devices filled up to their battery level, the song, brightness, and buttons for the microphone, Keep Awake, the timer and cleaning"></p>
<p align="center"><img src="docs/images/notch-live.png" width="690" alt="Live info beside the closed notch: charger, AirPods, the song, volume, timer, brightness, a screenshot, camera, muted microphone, low keyboard battery, Keep Awake, cut files"></p>
<p align="center"><img src="docs/images/notch-sound.png" width="700" alt="Sound page: a card for each app's volume, the song in Music's card, and dropdowns for speakers and microphone"></p>

It started as a battery widget, so this project and the widget are still called **Device Batteries**.

## Features
Turn Batteries, Sound, Shortcuts, Displays, the Shelf, Keep Awake, the timer and cleaning on or off under gear → **General**.

### In the notch or the menu bar
- **Home:** the app always opens here, with the first four batteries in your order (besides the Mac's), the song or the apps
  that play sound (the song in its player's volume row, with its buttons when you point at it), brightness of up to two
  screens with their **Auto** button, and four square buttons: mute the microphone, Keep Awake, the timer and cleaning. If you
  take one off Home, it's a small button beside the gear instead. The other pages have the details. What you
  turn off in the settings also disappears from Home. With only one page left, the app opens on that instead.
- **Customize Home:** the sliders button beside the gear. Drag the parts into your order, turn each on or off, and choose which
  batteries, which screens and how many apps to show. You can also add buttons to choose speakers and a microphone, and the
  shelf (in the notch).
  **Reset to Standard** brings back the original.
- **Notch:** click it, or just under it, and the app opens out of it. Click elsewhere or press Esc to close it. The pages are to
  the left of the notch, settings and the page's own buttons to the right. The panel grows out of the notch, and pages slide
  in from the side of their tab; with **Reduce motion** on in macOS's Accessibility settings, they fade instead.
- **Live info:** the closed notch widens for a few seconds when the charger is plugged in, Bluetooth headphones connect, or a
  battery is low or full, and when you use the brightness keys on a monitor. It also shows:
  - **Volume:** the level when it changes, instead of macOS's own picture. The volume keys need the same permission as the
    shortcuts; without it, or for speakers whose volume only they can change, macOS shows it as usual.
  - **Camera:** a green camera while any app uses one.
  - **Timer:** the time left, from the timer button beside the notch. When it's over it rings; click the notch to stop it.
  - **Screenshots:** a small picture of a new one for a few seconds; click it to put it on the Shelf (or open it without one).
    Gear → **General** → **Screenshots** → **Choose…** opens macOS's Screenshot toolbar, whose **Options** menu sets where they're saved.
    They're found anywhere in your home folder.
  - **Keep Awake:** a cup, and how long it's still on.
  - Scissors while cut files wait to be pasted, a red microphone while you're muted, and the player's icon with a moving
    waveform while a song plays in Spotify or Music.

  Gear → **General** → **Live Info** turns it all off, and gear → **Live Info** has a switch for each one, including
  whether MacExtras takes the volume keys.
- **Menu bar:** a battery icon and a taller panel instead. Choose with gear → **General** → **Show In**. Macs without a notch
  start with this; if you pick the notch there, it's a small black tab at the top of the screen.
- **Keep Awake:** the cup on Home. It stops your Mac and its screen from going to sleep by themselves, for
  15 minutes to 8 hours or until you turn it off, and you can add time while it's on. Closing the lid still puts a MacBook to sleep.
- **Cleaning:** the sparkles button on Home blocks the keyboard, trackpad and mouse and blacks out every screen for 1, 2 or 5 minutes,
  so you can wipe them. Hold both ⌘ keys for 3 seconds to stop early. It needs the same permission as the shortcuts; the power
  button and Touch ID still work, since macOS keeps those.

<p align="center"><img src="docs/images/notch-settings.png" width="560" alt="Settings in the notch"></p>
<p align="center">
  <img src="docs/images/panel-home.png" width="240" alt="Menu bar panel, Home">
  <img src="docs/images/panel-batteries.png" width="240" alt="Menu bar panel, Batteries page">
  <img src="docs/images/panel-sound.png" width="240" alt="Menu bar panel, Sound page">
</p>

<p align="center"><img src="docs/images/notch-customize.png" width="560" alt="Customizing Home"></p>

### Batteries
<p align="center"><img src="docs/images/notch-batteries.png" width="560" alt="Batteries page: a card for every device, with a drawing filled up to its level"></p>

- **Your devices:** Mac, iPhone, iPad, Apple Pencil, Apple Watch, AirPods and their case, and Bluetooth keyboards and mice that
  report a level. iPhone, iPad and Watch are read over Wi-Fi on the same network as your Mac, with no iOS app to install.
- **Desktop widget** styled like Apple's own, in small, medium and large sizes, light and dark mode ([pictures](#the-widget)).
- **Can replace the Mac's own battery icon:** same look, with an optional percentage. See
  [Replacing the Mac's battery icon](#replacing-the-macs-battery-icon).
- **Full names** on the Batteries page, as macOS gives them ("Alex’s iPhone"); Home shortens them to fit ("iPhone").
- **The Mac battery's health** on its card: maximum capacity and cycle count, as in System Settings, or "Service recommended".
- **Your order:** click the two arrows on the Batteries page and drag the cards. The order counts for Home and
  the widgets too: small and medium ones show the first 4, large the first 6.
- **Colours like Apple's:** green, yellow in Low Power Mode, red at 20 % and below, and ⚡ while charging. The card of
  a battery that needs charging is red.
- **Time left:** how long until your Mac's battery is empty or full.
- **Left and right earbuds** are both listed in the app and large widget, whenever macOS reports them. The level shown is
  the lower one.
- **Notifications** when any battery in the list is low (10, 20 or 30 %) or fully charged. Each of the two has
  its own switch. Once per charge, and earbuds and Apple Pencil topping up from above 80 % don't count.
- **Choose how often to check,** with a warning when a choice uses more battery.
- **Honest data:** readings older than 15 minutes show their age; older than an hour are dimmed. Devices that
  stop answering keep their last level for up to a week.

### The widget
<p align="center">
  <img src="docs/images/small-dark.png" height="150" alt="Small widget">
  <img src="docs/images/medium-dark.png" height="150" alt="Medium widget">
</p>
<p align="center">
  <img src="docs/images/large-dark.png" height="300" alt="Large widget">
  <img src="docs/images/medium-light.png" height="150" alt="Medium widget, light mode">
</p>

### Sound
Off until you turn it on, in the welcome page or under gear → **General**.

- **Volume for each app** that plays sound, a card each: drag its slider, or click its icon to mute it. Volumes are remembered.
  Past the tick an app gets louder than it plays by itself, up to 200%, shown in orange; peaks are softened so it doesn't crackle.
- **Now playing:** the song in Spotify or Apple Music shows in its player's card; point at the card for play and skip buttons.
  macOS asks once for each player before they work. It doesn't tell apps like this one what's playing elsewhere, such as in a
  browser.
- **Player:** click the song beside the closed notch for the album cover, a bar to jump through the song, the buttons and the
  player's volume. The grid button beside the notch shows the rest of the app.

<p align="center"><img src="docs/images/notch-player.png" width="700" alt="The player: album cover, song, a bar showing how far it is, buttons and volume"></p>

- **Speakers for each app,** when more than one is connected: music on one, everything else on another.
- **Choose the Mac's speakers and microphone** from two dropdowns.
- **Mute** every microphone at once, whichever one an app uses. An iPhone used as a microphone can't be muted; the app says so.
- **Your order of devices:** sort them under gear → **Sound**. With **Switch Automatically** on, the top connected one is used
  when something is connected or disconnected. It's on for microphones, so AirPods don't take over the Mac's microphone, which
  lowers their sound quality.

### Shortcuts
Off until you turn it on, in the welcome page or under gear → **General**. Each one has its own switch, and
⌘ stands in for the Windows key. These take over what ⌘ does in every app (the start or end of a line, Find, Duplicate,
the address bar, Save As), so turn off the ones you'd miss. ⌘V and ⌘M stay Paste and Minimize, so those two use ⌃⌥ (Control + Option).

| Keys | What it does |
|---|---|
| ⌘X, then ⌘V | Move files in Finder. Nothing moves until you paste |
| Enter / F2 / Delete | Open / rename / move to the Trash in Finder (F2 is fn+F2 on most Mac keyboards) |
| ⌥Tab | Switch between all windows, like Alt+Tab |
| ⌘ ← → ↑ ↓ | Snap a window to a half or quarter, fill the screen, restore, minimize |
| ⌘E, ⌘D, ⌘L | Open Finder, show the desktop, lock the screen |
| ⌃⌥V | Open the Mac's own clipboard history, like Win+V (macOS 26 or later) |
| ⌃⌥M | Mute or unmute your microphones |
| ⌘⇧S, ⌘Esc | Copy part of the screen, open Activity Monitor |

<p align="center"><img src="docs/images/notch-shortcuts.png" width="560" alt="Shortcuts settings"></p>

**Switching windows:** hold ⌥ and press Tab until the window you want is highlighted, then let go. ⇧Tab goes back, the arrow keys
and clicking work too, and Esc cancels. Minimized windows are included. It shows icons and names; **Show Previews** adds pictures
of the windows, which needs the Screen Recording permission.

<p align="center"><img src="docs/images/switcher.png" width="560" alt="Window switcher with seven windows"></p>

While you rename, search or use a dialog, keys work as usual. All shortcuts outside Finder pause while VoiceOver is on, because it
uses some of the same keys.

### Displays
Off until you turn it on, in the welcome page or under gear → **General**.

- **Brightness of every screen in one place:** a card for the Mac's own screen and each external monitor, with a drawing that
  brightens and dims with it. It changes the monitor's real backlight, like its own buttons do.
- **Keyboard light** of a MacBook.
- **Auto** on the Mac's own screen and the keyboard follows the light in the room, as in System Settings. It turns orange when
  macOS keeps the keyboard light off in a bright room; click it to choose a level yourself.
- **Brightness keys** change the monitor your mouse is on; hold ⌥⇧ for smaller steps. They need the same permission as shortcuts.
  Turn them off under gear → **Displays**.

Monitors need to support DDC/CI, which most computer monitors do and most TVs don't.

<p align="center"><img src="docs/images/notch-displays.png" width="560" alt="Displays page: a card for each screen and the keyboard, with Auto buttons"></p>

### Shelf
Only in the notch, and off until you turn it on, in the welcome page or under gear → **General**.

Drag files or folders onto the notch to keep them at hand, then drag them out again somewhere else, one by one or all together.
They stay where they are on your Mac: the shelf only points to them, and finds them again when they're moved or renamed. Files
leave the shelf once they're dropped somewhere. Double-click one to open it. Point at one for an AirDrop button, or send them
all with **AirDrop All**.

<p align="center"><img src="docs/images/notch-shelf.png" width="700" alt="Shelf page: four files as cards, a card to drop more, and buttons to drag all, AirDrop all and clear"></p>

### Light on resources
About 1 % of one CPU core in the background, helpers included, and 40 MB of memory, measured with everything turned on and
default settings. It uses more while it's open or changing an app's sound.

## Download
[**Download MacExtras.dmg**](https://github.com/dhruvil1808/MacExtras/releases/latest/download/MacExtras.dmg), the latest
release, for macOS 15 or later.

1. Open the DMG and drag MacExtras onto Applications.
2. Open it. macOS can't check the app, since it isn't notarized: click **Done**, then go to System Settings →
   **Privacy & Security**, click **Open Anyway** and enter your password. This happens once.
3. Then continue from step 3 of [Install](#install): the widget, Open at Login and the parts you want.

For iPhone, iPad and Watch batteries also install [Homebrew](https://brew.sh) and run `brew install libimobiledevice`. To
update, download it again and replace the app; its permissions stay. Building it yourself, below, avoids the warning.

## Requirements
- macOS 15 or later (built and tested on macOS 27)
- Xcode 16 or later, signed in with any Apple ID — a **free** account works
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- For iPhone/iPad/Watch: `brew install libimobiledevice`, and a cable for the first connection

## Install
Using an AI coding assistant? Ask it to follow [AGENTS.md](AGENTS.md).

1. **Apple ID in Xcode:** Xcode → Settings → Accounts → **+** → Apple ID. Select your team →
   **Manage Certificates…** → **+** → **Apple Development** (once).
2. **Build and install:**
   ```sh
   brew install xcodegen
   git clone https://github.com/dhruvil1808/MacExtras.git
   cd MacExtras
   scripts/rebuild.sh
   ```
   The script detects your team, builds the app, installs it to `~/Applications/MacExtras.app` and starts it.
   An older `BatteriesHub.app` (its former name) is replaced.
   It opens out of the notch, with a welcome page the first time. Without a notch, a battery icon appears in the menu bar.
3. **Add the widget:** right-click the desktop → **Edit Widgets…** → search **Device Batteries** → pick a size.
4. **Start at login:** click the notch (or the menu bar icon) → the gear → turn on **Open at Login**.
5. **Sound, Shortcuts, Displays and Shelf (optional):** turn them on in the welcome page, or later under gear → **General**.
   - Shortcuts need a permission: gear → **Shortcuts** → **Open Privacy Settings…** → turn on MacExtras, or add it with **+**.
     The brightness keys for monitors use the same one; the sliders and the shelf need none.
   - Window previews need Screen Recording, and the play and skip buttons ask to control Spotify or Music. Both are optional.
   - For sound, macOS asks the first time you change an app's volume or speakers.
6. **iPhone, iPad and Watch:** follow **[docs/device-setup.md](docs/device-setup.md)** (about 2 minutes).

### Replacing the Mac's battery icon
In the menu bar, the app's icon follows your Mac's battery and is drawn like the one in macOS 27.

1. Gear → set **Show In** to **Menu Bar**, and turn on **Open at Login** so it's there after a restart.
   **Show Percentage** is under **Batteries**.
2. Hide Apple's icon: on macOS 26 or later, System Settings → **Menu Bar** → turn off **Battery**. On macOS 15 it's under
   System Settings → **Control Center**.

What Apple's menu has and this doesn't: the Low Power Mode switch, apps using significant energy, and
charging options. Low Power Mode and charging options are also in System Settings → **Battery**.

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

### On your other Macs
`scripts/make-dmg.sh` packs the app you built into `build/MacExtras-<version>.dmg`, with a read-me. It isn't notarized, so on
another Mac it opens only after System Settings → **Privacy & Security** → **Open Anyway**. Its signature shows your
Apple ID's email and team id. `scripts/make-dmg.sh --upload` also adds it to the GitHub release for that version.

## How it works
| Source | How | Freshness |
|---|---|---|
| Mac | IOKit power-source notifications | live |
| AirPods, keyboards, mice | `system_profiler SPBluetoothDataType -json` + IOKit accessory power sources, every minute by default | ~1 min (last known level when disconnected) |
| iPhone, iPad, Watch | [libimobiledevice](https://libimobiledevice.org) over Wi-Fi or USB; looks for devices every 15 s, reads each once a minute by default; the Watch is read through its iPhone. Low Power Mode and Apple Pencil come from the device's log, every 10 min by default | whenever the device answers (locked phones answer now and then) |

- `Packages/BatteryCore` — data model, parsers (including the Mac battery's health), freshness and merge rules (unit-tested: `swift test --package-path Packages/BatteryCore`).
- `Packages/ExtrasCore` — rules for shortcuts, window snapping and switching, device order, messages to monitors, the shelf, Home's layout and boosted app volume (`swift test --package-path Packages/ExtrasCore`).
- `Hub/Island/` — the window around the notch, the wide panel that opens out of it, and live info.
- `Hub/` — the app: menu bar icon, panel and settings; collects readings and writes them to the App Group shared with the widget.
  `Hub/Sound`, `Hub/Shortcuts`, `Hub/Switcher`, `Hub/Displays` and `Hub/Shelf` hold those parts. App volumes use Core Audio
  process taps, the song the players' own announcements, shortcuts an event tap, and monitors DDC/CI messages over the display cable.
- `DeviceReader/` — small helper that reads iPhones/iPads/Watches over Wi-Fi or USB, in its own process.
- `Widget/` — WidgetKit extension (sandboxed) that only reads the shared file.
- `SharedUI/` — the ring and row views used by both.

## Privacy & security
[docs/permissions.md](docs/permissions.md) lists each permission, what needs it, and what happens without it.

- Everything stays on your Mac. The app opens no network ports and sends nothing about you anywhere. The only download is
  a song's album art from Spotify, at the secure address Spotify gives.
- The app runs outside the app sandbox (needed to read Bluetooth info, run its helper and handle shortcuts), with the hardened runtime enabled.
  The widget is sandboxed.
- Only iPhones and iPads that already trust this Mac are contacted, and they're only asked for name, model and battery.
- iOS doesn't answer questions about Low Power Mode, so every 10 minutes by default the app listens to the log of the device's
  home screen process for up to 45 seconds. It keeps only device names, on/off and an Apple Pencil's
  battery, and discards everything else.
  You can change how often, or turn it off, under gear → **Batteries**.
- The `DeviceReader` helper may load Homebrew's libimobiledevice, so library validation is off for that helper only. Any app can
  change Homebrew's files, so the helper runs as a program of its own and can't use MacExtras's permissions.
- **Shortcuts** and **Brightness Keys** only compare keys with the ones listed above; nothing you type is saved or logged.
- **Sound** from an app whose volume or speakers you changed passes through this app on its way out, and is never recorded.
  Other apps' sound isn't touched.
- **Now playing** only listens to Spotify and Music on this Mac.
- **Window previews** are off until you turn them on. The pictures are only made while the switcher is open, stay in memory, and
  are never saved.
- A few things use undocumented parts of macOS, so an update could break them: checking the sound permission, finding which app
  a helper process belongs to, locking the screen, opening the clipboard history, telling windows apart, and changing
  the brightness of screens and the keyboard, and their automatic brightness.
- The kinds of devices and their levels appear in the Mac's own system log, for troubleshooting; their names don't.

## Troubleshooting
- **Widget says batteries are turned off:** turn on gear → **General** → **Batteries**.
- **Widget says "Open MacExtras":** start the app from `~/Applications`; click the notch to check that it's running.
- **A phone or Watch doesn't appear:** see the troubleshooting section in [docs/device-setup.md](docs/device-setup.md).
- **Debug log:** `/usr/bin/log stream --info --predicate 'category == "hub"'` for batteries, or `"extras"` for
  everything else.
- **No battery notifications:** turn them on under gear → **Batteries**, and allow notifications for MacExtras in
  System Settings → **Notifications**. Batteries whose last reading is over 15 minutes old are skipped, and a device with a
  charge limit (such as 80 %) never counts as fully charged.
- **An app's volume slider says "In call":** apps that are using the microphone keep their normal volume and
  speakers. macOS turns down all other sound during a call, and sound played through this app would count as that.
- **An app is loud, or on the wrong speakers, for a moment when it starts playing:** your choice applies a fraction of a second later.
- **The song doesn't show up:** only Spotify and Apple Music are supported, and it may take until the next song or pause.
- **The play and skip buttons do nothing:** allow MacExtras to control the player in System Settings → **Privacy & Security** →
  **Automation**.
- **All browser tabs share one volume:** browsers mix them before macOS gets the sound.
- **Shortcuts do nothing:** check the permission under gear → **Shortcuts**. An orange dot on the gear means it's missing.
- **A window is missing from the switcher:** windows on other Spaces or in full screen show up as one entry for their app, and
  only when the app has no window on this Space.
- **The switcher shows icons but no pictures:** turn on **Show Previews** under gear → **Shortcuts** and allow Screen Recording,
  then quit and reopen MacExtras. Minimized windows usually have none.
- **⌃⌥V opens Spotlight but shows nothing:** the clipboard history is part of Spotlight and has to be turned on there. MacExtras
  only opens it, and never reads or saves what you copy.
- **A file on the shelf is gone:** it was dropped somewhere, deleted, or is on a drive that's not connected.
- **The brightness keys don't change the monitor:** move the mouse onto it, and check the permission under gear → **Displays**.
- **A monitor says "Not available":** turn on **DDC/CI** in its own menu, or try another cable or port. Docks and adapters can
  block it too.
- **Keyboard/mouse missing:** check that `pmset -g accps` lists it; some accessories don't report a battery level to macOS.
- **A device isn't on Home:** click the sliders button on Home → **Batteries**, and turn it on.
- **A device is in the app but not the widget:** click the two arrows on the Batteries page and drag it closer to the start.
- **Clicking the desktop while the notch is open only closes it:** click again to show the desktop. Otherwise macOS would slide
  all windows away while the app closes.
- **The app is gone from the menu bar:** it's in the notch, or in the small black tab at the top of the screen.

## License
[MIT](LICENSE)
