# iPhone, iPad & Apple Watch setup

The Mac reads your iPhone and iPad directly while they're on the same network, and your Apple Watch through
its iPhone. You connect each iPhone or iPad with a cable once.

1. On the Mac: `brew install libimobiledevice`
2. Connect the iPhone (or iPad) with a cable, unlock it and tap **Trust**.
3. In Finder, select it in the sidebar → **General** → turn on **Show this iPhone when on Wi-Fi** (or **iPad**) → **Apply**.
4. Unplug. It appears on the app's Batteries page within a few minutes, along with a Watch paired to that iPhone. Repeat for
   each device. Home shows the first four; choose others with its sliders button.

## Good to know
- A locked or sleeping device answers only now and then. Its last level stays, with its age, for up to a week.
- Low Power Mode (shown in yellow) is checked every 10 minutes by default, and can take longer to show or clear while the device
  is idle. The refresh button (↻) on the Batteries page checks right away.
- An Apple Pencil appears through its iPad, while it's connected to it. It's read together with Low Power Mode, so it
  updates just as often, and not at all when that is **Off**.
- To change how often levels, charging or Low Power Mode are checked, open the gear → **Batteries**. Checking more often uses
  more of the device's battery. With Low Power Mode set to **Off**, the device's log is never read.
- Away from your Mac's network there are no updates until you're back.
- Give each device its own name (Settings → General → About → Name); devices with the same name share one row.
- This uses Apple's undocumented device-sync protocol, so an iOS update could break it.

## Troubleshooting
- **Device never appears:** run `idevice_id -n` a few times with the device unlocked. If it's never listed, redo the
  steps above and check that both are on the same network.
- **Just installed libimobiledevice:** click refresh on the Batteries page; otherwise the app looks for it every 10 minutes.
- **Watch missing:** it's read through its iPhone, so the iPhone has to be set up and reachable.
