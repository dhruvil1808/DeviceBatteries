# iPhone, iPad & Apple Watch setup

Your devices report their battery to the Mac by saving a tiny file to iCloud Drive with one shortcut.
You build it once on the iPhone; it syncs to your iPad and Apple Watch. About 10 minutes.

**Before you start:** give each device its own name — Settings → General → About → Name
(e.g. "Alex's iPhone", "Alex's iPad"). Devices with the same name overwrite each other's file.

## 1. Build the "Report Battery" shortcut (iPhone)

Shortcuts → **+** → name it **Report Battery**. Add these actions in order (search for each name):

1. **Get Battery Level**
2. **Is Connected to Charger** — *optional*; the name varies by iOS version (search "charger").
   Skip it if you can't find it; you just won't see a ⚡ for that device.
3. **Get Device Details** → tap the blue word → **Device Name**
4. **Get Device Details** → **Device Model**
5. **Current Date**
6. **Format Date** → Date Format **ISO 8601**, **Include Time** on
7. **Dictionary** → add these items (tap *Add new item*, choose the type, type the key, insert the variable as value):

   | Type | Key | Value |
   |---|---|---|
   | Text | `name` | Device Name |
   | Text | `model` | Device Model |
   | Number | `level` | Battery Level |
   | Text | `charging` | Is Connected to Charger *(leave out if you skipped step 2)* |
   | Text | `date` | Formatted Date |

8. **Save File** → **Ask Where to Save** off → **Subpath:** type `DeviceBatteries/`, insert the
   **Device Name** variable, then type `.json` → **Overwrite If File Exists** on.

Then tap **ⓘ**: turn **Show When Run** off and **Show on Apple Watch** on.

**Test:** run it once. In the Files app you should see
*iCloud Drive → Shortcuts → DeviceBatteries → <your device name>.json*, and within about a minute the
device appears in the Mac widget.

## 2. Run it automatically (iPhone)

Shortcuts → **Automation** → **+** → choose a trigger → **Run Immediately**, **Notify When Run** off →
action **Run Shortcut → Report Battery** → **Done**. Recommended set:

| Trigger | Setting |
|---|---|
| Charger | Is Connected |
| Charger | Is Disconnected |
| Battery Level | Falls Below 50 %, 20 %, 10 % (one each) |
| Battery Level | Rises Above 50 %, 90 % (one each) |
| Time of Day | 8:00, 12:00, 18:00, 22:00 (one each, Daily) |

For updates every 10 %, add *Falls Below* and *Rises Above* for every 10 % step instead.

## 3. iPad
The shortcut syncs automatically. Run it once on the iPad, then check its **Automation** tab — if the
automations aren't there, create the same set.

## 4. Apple Watch
The Watch can run the shortcut itself (it reports the **Watch's** battery). watchOS has no battery or
time automations, so pick one or more ways to run it:
- **Complication:** edit your watch face → add the **Shortcuts** complication → choose *Report Battery*.
  One tap from the face updates the Mac.
- **Workout:** on watchOS 27, add a *When I start a workout* automation that runs *Report Battery*.
- **Siri:** "Report Battery".

## Troubleshooting
- **Device never appears:** run the shortcut by hand and look for the file under *iCloud Drive → Shortcuts*.
  The Mac finds battery files anywhere inside the Shortcuts folder, so the exact subfolder doesn't matter —
  but each device must save to its **own** file name (use the Device Name variable).
- **Shows but old / dimmed:** Low Power Mode or poor connectivity delays iCloud. Automations only run when
  their trigger happens; the widget always shows the age of each reading.
- **No ⚡ for a phone:** the charging action isn't in your shortcut (step 2 is optional). Non-English devices:
  set the `charging` item's type to **Boolean**.
- **Wrong percentage like 1 %:** the Dictionary's `level` must be **Battery Level**.
- **On the Mac:** menu bar battery icon → refresh button.
