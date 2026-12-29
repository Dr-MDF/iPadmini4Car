# iPadmini4Car — turn an iPad mini 4 into a car head unit

**by Dr.MDF**

![iPadmini4Car: Waze and the dashboard side by side](docs/screenshot.png)

iPadmini4Car turns a jailbroken iPad mini 4 into a dedicated car screen: your
navigation app on one side, a big driver-friendly dashboard on the other, and
it wakes up and goes to sleep with the car.

It was built and tuned on a real iPad mini 4 (A8, 2 GB RAM). Most of the work
went into making an old iPad responsive while it runs navigation and music
at the same time.

## Features

- **Car dashboard app** ("Car"): big clock, battery and temperature,
  now-playing with artwork, large play/pause/skip buttons, a draggable
  progress bar, thick volume and brightness sliders, and an audio output
  picker (Bluetooth / car stereo).
- **16 languages**: English, Hebrew, Arabic, Russian, Ukrainian, Spanish,
  French, German, Italian, Portuguese, Turkish, Polish, Dutch, Chinese
  (Simplified), Japanese and Korean, with right-to-left layout for Hebrew and
  Arabic. The first launch follows the iPad's language. The globe button
  next to the audio picker switches between the iPad's languages and English.
  To add a language, edit `tools-dev/gen_strings.py` and run it.
- **Split View with your navigation app.** Opens automatically side by side
  and remembers the split ratio you drag to.
- **Choose your navigation app**: Waze (default), Google Maps or Apple Maps
  (from the menu in the Car app).
- **Three pages, one swipe apart**: player, calls, places. Each swipe turns
  exactly one page; nothing scrolls freely.
- **Calls page**: favorite contacts as big tiles, and recent calls synced from
  your iPhone. One tap calls right away through the iPhone, without asking to
  confirm.
- **Places page**: your saved Waze places (Home, Work, favorites) as big tiles.
  Drag to reorder, long-press to hide or remove (also on the calls page).
- **Power automation** (the car's 12 V is the trigger):
  - Car on: wakes the screen, unlocks (no passcode), turns Low Power Mode off,
    restores your driving brightness and opens the split screen.
  - Car off (after 8 s, so engine cranking is ignored): pauses music, turns
    Low Power Mode on, locks and turns the screen off.
  - Brightness is remembered separately for **day and night** (by local
    sunrise and sunset), so plugging in at night restores your night level.
- **GPS from your iPhone** (PhoneGPS): Wi-Fi iPads have no GPS. PhoneGPS feeds
  the iPhone's GPS (NMEA over TCP, from apps like *Share GPS* or *GPS2IP*)
  into the navigation app over the iPhone's Personal Hotspot, and falls back
  to the iPad's own location if the feed stops.
- **Performance**:
  - `carprio` keeps the music app responsive while navigation is drawing.
    Measured play/pause: 1–7 s before, about 0.3–0.5 s after.
  - Waze's map is capped at 30 fps.
  - Waze's background shader compiling only uses idle CPU.
- **Waze Split View fix**: keeps Waze's cards and the "Go" button inside its
  half of the screen.
- **Swipe shortcut**: swiping to the widgets page opens the navigation app
  instead.
- **Debloat scripts**: optional scripts that switch off background daemons a
  car screen doesn't need, and can be undone.

## Requirements

- **iPad mini 4** (iPad5,1 / iPad5,2). Developed and tested on iPadOS 15.8.4,
  Wi-Fi model.
- **Rootless jailbreak** (Dopamine), with **TrollStore** for installing the app.
- **SSH access as root with a key** (see `scripts/ssh-keyonly.sh`).
- A music app that supports system media controls (developed with Spotify).
- A navigation app: Waze, Google Maps or Apple Maps.
- Optional: an iPhone with a GPS-sharing app (TCP NMEA, port 10110).
- To build: macOS with [Theos](https://theos.dev) (iPhoneOS 15.6 SDK) and `ldid`.

> Only Waze has been tested on a real device. Google Maps and Apple Maps
> support is implemented but untested. Please report how it works for you.

## Install

1. Jailbreak with Dopamine and install TrollStore.
2. Set up root SSH with your key. Copy your key to the iPad's `mobile` user,
   then on the iPad run as root:
   ```sh
   sh scripts/ssh-keyonly.sh
   ```
3. Build (or download `dist/` from Releases):
   ```sh
   THEOS=~/theos ./build.sh
   ```
4. Install. Over USB:
   ```sh
   iproxy 2222 22 &
   ./install.sh root@localhost -p 2222
   ```
   Over Wi-Fi:
   ```sh
   ./install.sh root@<iPad IP>
   ```
5. Open the **Car** app once and allow Contacts access (used for names in
   recent calls).
6. Pick your navigation app in the Car app: swipe to the last page, then tap
   **Navigation: … ▾**.
7. For calls: sign in to **FaceTime** on the iPad with the same Apple ID as the
   iPhone, and allow the iPad in the iPhone's *Settings → Phone → Calls on
   Other Devices*. Without FaceTime the iPad silently ignores incoming calls.

Optional debloat (run as root on the iPad):

```sh
sh scripts/debloat.sh A        # analytics, ads, photo analysis, Screen Time, Home, Game Center
sh scripts/debloat.sh B        # Siri (turn Siri off in Settings first)
sh scripts/debloat.sh C        # Mail
sh scripts/debloat-restore.sh  # undo everything
```

## Settings

Files marked (jb) live in `/var/jb/var/mobile/Library/Preferences/`, where
apps' sandboxes can read them. The others live in `/var/mobile/Library/Preferences/`.

| File / key | What it does |
|---|---|
| (jb) `com.drmdf.carhome.nav.plist` → `NavApp` | Navigation app bundle id (set from the Car app). |
| `com.drmdf.carhomesb.plist` → `SpaceConfiguration` | Split ratio: 2 = nav 1/3, 3 = half/half, 4 = nav 2/3 (remembered automatically). |
| `com.drmdf.carhomesb.power.plist` → `DayBrightness`, `NightBrightness` | Saved driving brightness (automatic). |
| `com.drmdf.carhomesb.power.plist` → `Latitude`, `Longitude` | Your location for sunrise/sunset. **Set this** (default: 32.0, 34.8). |
| (jb) `com.drmdf.wazefix.plist` → `fps` | Waze map frame cap (default 30). Applied live: `notifyutil -p com.drmdf.wazefix.fps`. |
| `com.drmdf.swipetonav` → `BundleID` | App opened by the swipe shortcut (default: the navigation app). |
| `com.drmdf.phonegps.plist` → `Host`, `Port` | In the navigation app's **data container** (`Library/Preferences/`). Extra iPhone address and port (default 10110). The hotspot address `172.20.10.1` is always tried. |

## Troubleshooting

- Power automation log: `/var/mobile/carhome-power.log`.
- Simulate the car without unplugging:
  ```sh
  notifyutil -p com.drmdf.carhome.poweroff
  notifyutil -p com.drmdf.carhome.poweron
  ```
- Reopen the split screen:
  ```sh
  notifyutil -p com.drmdf.carhome.split
  ```
- Screenshot to `/var/mobile/carhome-snap.png`:
  ```sh
  notifyutil -p com.drmdf.carhome.snap
  ```
- Media latency benchmark:
  ```sh
  mrbench resume 3
  mrbench skip 3
  ```
- Process priority tool: `setprio <pid> show|fg|roleN|bg|normal`.
- Turn off the priority daemon:
  ```sh
  launchctl unload /var/jb/Library/LaunchDaemons/com.drmdf.carprio.plist
  ```
- After a reboot, re-jailbreak with Dopamine. Nothing runs until you do.

## Components

| Folder | Type | Purpose |
|---|---|---|
| `CarHome` | App (TrollStore) | The dashboard. |
| `CarHomeSB` | SpringBoard tweak | Split View and power automation. |
| `WazeSplitFix` | Waze tweak | Split View layout fix and 30 fps cap. |
| `PhoneGPS` | Navigation app tweak | iPhone GPS over Wi-Fi. |
| `SwipeToNav` | SpringBoard tweak | Widgets page swipe opens the navigation app. |
| `carprio` | Root daemon | Keeps the music app ahead of the navigation app for CPU. |
| `setwallpaper`, `setprio`, `mrbench`, `axset` | Command-line tools | Wallpaper, priorities, media latency, accessibility. |
| `scripts/` | Shell | Debloat, undo, root SSH with a key. |

## Uninstall

```sh
dpkg -r com.drmdf.carhomesb com.drmdf.wazesplitfix com.drmdf.phonegps com.drmdf.swipetonav \
        com.drmdf.carprio com.drmdf.setprio com.drmdf.mrbench com.drmdf.axset com.drmdf.setwallpaper
```

Then delete the Car app in TrollStore.

## Credits and license

iPadmini4Car is created by **Dr.MDF**. Released under the [MIT License](LICENSE). Keep the
copyright notice when you reuse or redistribute this code.
