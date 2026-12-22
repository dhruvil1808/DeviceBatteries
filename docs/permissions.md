# Permissions

What each part of MacExtras needs from macOS, when it's asked for, and what happens without it. Most parts need nothing.
Every permission can be taken back in System Settings → **Privacy & Security**; what needs it then stops until it's given again.

## At a glance

| Permission (System Settings) | Needed by | Asked |
|---|---|---|
| **Accessibility** | Shortcuts, window switcher, volume keys, monitor brightness keys, cleaning mode | By you: gear → **Shortcuts** → **Open Privacy Settings…** |
| **Screen & System Audio Recording** → *System Audio Recording Only* | Volume and speakers for each app | By macOS, the first time you change an app's volume or speakers |
| **Screen & System Audio Recording** → *Screen & System Audio Recording* | Window switcher previews, if turned on | By you: gear → **Shortcuts** → **Show Previews** |
| **Automation** → Spotify, Music | The song's buttons, progress and album | By macOS, the first time a button is used |
| **Notifications** | Low and full battery notifications | By macOS, when the app first starts, since low battery notifications are on to begin with |
| **Files & Folders** → Desktop, Documents, Downloads | Pictures of new screenshots and of Shelf files kept there | By macOS, sometimes, when a picture is made |
| **Login Items** | Open at Login | No question; macOS says it was added |

Nothing asks for the camera, the microphone, contacts, calendars, location, Bluetooth, the local network or full disk access.

## Each part

### Batteries and the widget
- **Mac, Bluetooth and Magic devices, AirPods:** nothing. Read from the battery and Bluetooth information macOS gives every app.
- **Battery health:** nothing. Read from `system_profiler`, the same as System Information.
- **iPhone, iPad, Watch, Apple Pencil:** nothing on the Mac. The device must already trust the Mac (connect it with a cable once,
  tap **Trust**) and Homebrew's `libimobiledevice` must be installed; see [device setup](device-setup.md).
- **Notifications** for low and full batteries: asked when the app first starts, since low battery notifications are on to
  begin with. Without it they're not shown, and the Batteries settings say so.
- **The widget:** nothing. It's sandboxed and only reads the levels the app saves.

### Sound
- **Volume and speakers for each app:** *System Audio Recording Only*. macOS asks the first time an app's volume or speakers
  are changed. The app's sound passes through MacExtras on its way to the speakers and is never recorded or saved. Without it the
  sliders stay at 100% and the Sound page offers the settings.
- **Choosing speakers and the microphone, muting the microphone, the volume:** nothing.
- **The song in the notch and on Home:** nothing. Spotify and Music announce what they play.
- **The song's buttons, progress, album and art:** *Automation* for Spotify and for Music, asked by macOS the first time. Without it
  the song still shows, and the buttons offer the settings.

### Shortcuts and the window switcher
- **All shortcuts:** *Accessibility*. It lets MacExtras see key presses, act on the few listed in the Shortcuts settings, move
  windows and press keys for you. Nothing typed is saved or logged, and macOS hides what's typed in password fields from every app.
  Without it the shortcuts do nothing, and an orange dot on the gear says the permission is missing.
- **Window switcher:** *Accessibility*, the same permission.
- **Previews in the window switcher:** *Screen & System Audio Recording*, only if **Show Previews** is on. The pictures are only made
  while the switcher is open, stay in memory, and are never saved.

### Displays
- **Brightness of the Mac's screen, monitors and the keyboard light:** nothing.
- **Brightness keys for monitors:** *Accessibility*, the same permission as the shortcuts.

### Live info beside the notch
- **Charger, headphones, low batteries, brightness, song, timer, camera on, microphone muted, Keep Awake, cut files:** nothing.
  The camera is only asked whether it's in use; it's never opened.
- **Volume:** nothing to show it. Taking the volume keys from macOS needs *Accessibility*.
- **Screenshots:** nothing to notice them. Showing the picture can make macOS ask for the **Desktop** folder (or wherever
  screenshots are saved).
- **Where screenshots are saved** (gear → **General** → **Screenshots**): nothing. It opens macOS's Screenshot toolbar, whose
  Options set the folder; MacExtras can't change or read it.

Each one has its own switch under gear → **Live Info**.

### Shelf
- Nothing to keep files: dropping a file on the notch is your permission. Files stay where they are; the Shelf only remembers
  where. After a restart, pictures of files in Desktop, Documents or Downloads can make macOS ask for that folder.
- **AirDrop:** nothing. macOS shows its own window to choose a device.

### Keep Awake, timer and cleaning
- **Keep Awake and the timer:** nothing.
- **Cleaning:** *Accessibility*, to block the keyboard and trackpad. It ends by itself, after 5 minutes at most, or when both ⌘ keys are
  held for 3 seconds. The power button and Touch ID still work.

### Open at Login
macOS adds MacExtras to System Settings → **General** → **Login Items & Extensions** and shows a notification that it did.

## Entries you may see in the Mac's log
- **Microphone:** CoreAudio, part of macOS, checks whether voice isolation is allowed whenever an app uses sound. It's a check
  without a question, and MacExtras records nothing.
- **Contacts and Calendars:** Spotlight checks these for every app that searches it. MacExtras searches only your home folder,
  for new screenshots, and macOS refuses quietly because the app has no permission for either.

## What MacExtras can do with these
- **Network:** the only thing it downloads is a song's album art, from the address Spotify gives (secure web addresses only).
  It opens no network ports and sends nothing about you anywhere.
- **The helper for iPhones and iPads** runs as a program of its own, so it can't use any of the permissions above.
- **The app isn't sandboxed**, because shortcuts, Bluetooth information and the helper need that. It runs with the hardened runtime,
  which keeps other programs from changing its code or attaching to it.
