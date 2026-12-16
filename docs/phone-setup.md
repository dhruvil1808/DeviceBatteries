# iPhone & iPad setup (≈10 minutes per device)

Your iPhone and iPad report their battery to the Mac widget by saving a tiny file to iCloud Drive.
You build one shortcut ("Report Battery") and a few automations that run it.

## 1. Build the "Report Battery" shortcut (on iPhone)

Shortcuts app → **+** → name it **Report Battery**. Add these actions in order
(tap the search bar at the bottom and type the name):

| # | Action | Setting |
|---|--------|---------|
| 1 | **Get Battery Level** | — |
| 2 | **Is Charging** *(on some versions: "Is Connected to Charger" — search "charg")* | — |
| 3 | **Get Device Details** | tap the detail → **Device Name** |
| 4 | **Get Device Details** | tap the detail → **Device Model** |
| 5 | **Current Date** | — |
| 6 | **Format Date** | Date Format: **ISO 8601**, Include Time: **on** |
| 7 | **Text** | type the template below, inserting variables where shown |
| 8 | **Set Name** | Name: insert **Device Name** variable, then type `.json` |
| 9 | **Save File** | **Ask Where to Save: off** · Subpath: `DeviceBatteries/` · **Overwrite If File Exists: on** |

Text template for step 7 — the parts in [brackets] are variables (long-press in the text field → *Insert Variable*):

```
{"name":"[Device Name]","model":"[Device Model]","level":[Battery Level],"charging":"[Is Charging]","date":"[Formatted Date]"}
```

Then open the shortcut's settings (ⓘ) and turn **off "Show When Run"**.

**Test it:** tap the shortcut once. Within about a minute the Mac widget (and the Batteries Hub
menu) shows your iPhone. The file lands in *Files → iCloud Drive → Shortcuts → DeviceBatteries*.

> iOS 27 shortcut: with Apple Intelligence you can instead describe it —
> "Save a text file named after my device to DeviceBatteries in iCloud with my battery level,
> whether it's charging, the device model and the current date in ISO 8601 as JSON" —
> then check the result matches the table above (especially the file name and folder).

## 2. Automations (on iPhone)

Shortcuts → **Automation** → **+** → pick the trigger → choose **Run Immediately**, turn **Notify When Run off**
→ action **Run Shortcut → Report Battery**.

**Full set (updates every 10 %):**
- **Charger** → *Is Connected*
- **Charger** → *Is Disconnected*
- **Battery Level** → *Falls Below* 90, 80, 70, 60, 50, 40, 30, 20, 10 (one automation each)
- **Battery Level** → *Rises Above* 10, 20, 30, 40, 50, 60, 70, 80, 90 (one automation each)

**Minimum set (less tapping):** Charger connected + disconnected; Falls Below 50, 20, 10;
Rises Above 50, 90; **Time of Day** 8:00, 12:00, 18:00, 22:00.

## 3. iPad

The **Report Battery** shortcut syncs to the iPad through iCloud automatically. Open Shortcuts on the
iPad and check the Automation tab: if the automations aren't there, create the same set on the iPad.
Run the shortcut once on the iPad to test.

## Troubleshooting
- **Device never appears:** run the shortcut by hand, then check the file exists in
  *Files → iCloud Drive → Shortcuts → DeviceBatteries*. If it's somewhere else, make sure
  *Ask Where to Save* is off and the subpath is exactly `DeviceBatteries/`.
- **Shows but very old:** Low Power Mode and poor connectivity delay iCloud sync. The widget always
  shows the age and dims readings older than 1 hour.
- **Wrong percentage like 1 %:** make sure the Text action inserts **Battery Level**, not a rounded or
  boolean variable.
- **Mac side:** click the battery icon in the menu bar → *Refresh Now*.
