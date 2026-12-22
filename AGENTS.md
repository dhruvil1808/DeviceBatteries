# Guide for AI coding assistants

MacExtras is a macOS app in the notch or menu bar (batteries, sound, shortcuts, brightness and a shelf for files) plus a
desktop widget called Device Batteries, which is also the name of the Xcode project. Each GitHub release has a DMG that isn't notarized; installing it for someone here means building from source.
Background is in [README.md](README.md); iPhone, iPad and Watch setup is in [docs/device-setup.md](docs/device-setup.md).

## Installing it for someone
Run the commands yourself. Steps marked **person** need clicks, a sign-in or a device in hand: explain them, then
wait for the person to confirm. Never ask for their Apple ID password.

1. **Check the Mac:** `sw_vers -productVersion` must be 15 or later.
2. **Xcode:** `xcodebuild -version` must succeed.
   **Person:** otherwise install Xcode from the App Store (a very large download) and open it once.
3. **Homebrew:** `brew --version` must succeed.
   **Person:** otherwise install it from https://brew.sh (it asks for the Mac password).
4. **Tools:** `brew install xcodegen`. For iPhone, iPad or Watch also `brew install libimobiledevice`.
5. **Certificate:** `security find-certificate -c "Apple Development" >/dev/null && echo ok` must print `ok`.
   **Person:** otherwise Xcode → Settings → Accounts → **+** → Apple ID, then select the team →
   **Manage Certificates…** → **+** → **Apple Development**.
6. **Build and install:** `scripts/rebuild.sh`. It takes a few minutes, replaces `~/Applications/MacExtras.app`, and
   restarts the app. Problems are explained in its output; the full build log is `build/last-build.log`.
   **Person:** if macOS asks to use a signing key, enter the Mac password and choose **Always Allow**.
7. **Check it runs:** `pgrep -x MacExtras` prints a process id, and this lists the kinds of batteries found:
   `/usr/bin/log show --last 5m --info --predicate 'category == "hub"' --style compact | tail -1`
8. **Person:** right-click the desktop → **Edit Widgets…** → search **Device Batteries** → pick a size. Then click
   the notch (without one: the battery icon in the menu bar) → gear → **Open at Login**.
9. **Person, optional:** to use this app's battery icon instead of Apple's, set gear → **General** → **Show In** to **Menu
   Bar** and turn off **Battery** in System Settings → **Menu Bar** (macOS 15: **Control Center**). Do step 8 first, or no battery icon is left after a restart.
10. **Person, optional:** gear → **General** turns on **Sound** (volume and speakers for each app, the song, preferred
    microphone) and **Shortcuts** (Windows habits and a window switcher). Shortcuts need a permission: gear → **Shortcuts** → **Open Privacy Settings…** → turn on
    MacExtras. For sound, macOS asks the first time an app's volume or speakers are changed. **Displays** (brightness of
    screens, monitors and the keyboard) needs no permission, except for the brightness keys, which use the same one as shortcuts.
    **Shelf** (files dragged onto the notch) needs none. Pictures in the window switcher (gear → **Shortcuts** → **Show
    Previews**) need Screen Recording, and macOS asks before the song's buttons can control Spotify or Music. All permissions are
    in [docs/permissions.md](docs/permissions.md).
11. **Person, optional:** the sliders button on Home chooses what's on the app's first page.

### iPhone, iPad and Watch
1. **Person:** connect the iPhone or iPad with a cable, unlock it, tap **Trust**. In Finder, select it → **General** →
   **Show this iPhone when on Wi-Fi** (or **iPad**) → **Apply**.
2. `idevice_id -l` lists devices on a cable. After unplugging, `idevice_id -n` lists them over Wi-Fi; try it several times
   over a few minutes with the device unlocked, since locked devices answer only now and then.
3. Run the log command from step 7 again: the device should be listed. A Watch appears through its paired iPhone.

These tools print device ids; don't post them publicly.

## Working on the code
- The app is in the notch (`Hub/Island`, wide `NotchPanel`) or the menu bar (`HubPanel`), chosen by `AppPlace`. Both get a
  `PanelState` and share the pages and `SettingsContent`, which use `\.isWide` to lay themselves out.
- `Hub/HomePage.swift` is the first page and reuses rows of the others; `Hub/HomeEditor.swift` changes what's on it.
  `HomeLayout` in `ExtrasCore` has the layout rules. New parts of Home that aren't in the standard layout are `isExtra`.
- `Hub/Drawings.swift` draws the devices and screens on Home, Batteries and Displays.
- `Hub/Island/LiveInfo.swift` decides what the closed notch shows. Check changes to either design in both places.
- Panel, icon and settings are in `Hub/`; battery settings are saved in the app's `UserDefaults` by `HubController`.
- The pictures in `docs/images` show made-up devices; keep it that way. `open ~/Applications/MacExtras.app --args -demo YES`
  starts the app with them (`Hub/Demo.swift`): nothing is read from the Mac's devices or saved. Quit it and open the app
  normally afterwards. The desktop widget still shows real devices. Add `-renderPictures "$PWD/docs/images"` to redraw
  `notch-home`, `notch-batteries`, `notch-sound`, `notch-displays`, `notch-shelf`, `notch-player`, `notch-shortcuts`, `notch-settings`, `notch-customize`, `notch-live`, `panel-home`, `panel-batteries` and `panel-sound`
  (`Hub/DocPictures.swift`); it quits when done.
  They follow this Mac's Home layout and which parts are on, so check them before committing.
- `Hub/Switcher` is the ⌥Tab window switcher, run by `Hub/Shortcuts/KeyListener.swift`.
- `Hub/Sound`, `Hub/Shortcuts`, `Hub/Displays` and `Hub/Shelf` (notch only) are the other parts, turned on and off by
  `Hub/Extras.swift`; batteries by `HubController.isOn`. They save their own settings.
- Tests: `swift test --package-path Packages/BatteryCore`, and the same for `Packages/ExtrasCore`.
  Battery parsing, merging and ordering rules live in the first; shortcut, snapping, device order, monitor
  message, shelf, window switcher, keyboard light, Home layout, app volume (slider, limiter), volume key and timer text rules in the second. Add tests with changes.
- `DeviceBatteries.xcodeproj` is generated from `project.yml` by `scripts/rebuild.sh`; edit `project.yml`, never the project.
- `config.env` and `build/` are local and git-ignored. Keep team ids, serial numbers, and real device names out of commits.
- `scripts/rebuild.sh` replaces the installed app, so ask before running it when you only need to check that the code builds.
