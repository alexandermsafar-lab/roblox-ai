# GentleWake ☀️

An iPhone alarm built to wake you at 7:00 **gradually and calmly, so you get up because you want to**, not jolted awake and grumpy.

| Evening | Night | Sunrise | Wake-up | Morning |
|---|---|---|---|---|
| ![Evening](screenshots/home.png) | ![Night](screenshots/night.png) | ![Sunrise](screenshots/sunrise.png) | ![Wake-up](screenshots/live.png) | ![Morning](screenshots/morning.png) |

*Real iOS Simulator screenshots, captured automatically by the build (see "Automatic build check" below).*

## How it wakes you up

| Technique | What GentleWake does | Why it helps |
|---|---|---|
| **Claude talks you awake** | At wake-up time Claude speaks to you in a calm female voice: the time, your reason to get up, a nudge to sit up. It repeats every 30–50 s, softly, until you **press and hold** "I'm awake" for 2 seconds (so a sleepy tap can't switch it off). |  Being spoken to kindly wakes you without the stress jolt of a siren. |
| **Sunrise light** | In Nightstand mode the screen sits pure black with a dim red clock. Over the 10–45 min before your alarm it glows deep red → orange → warm amber. | Light before sound lowers melatonin, so you're mostly awake before the alarm. |
| **Sound that rises from silence** | A live-generated soundscape (dawn birds, warm chimes, ocean, rain) fades in from zero on a curve that matches how ears hear loudness. | A sudden loud alarm sets off a stress response. A slow rise brings you up through light sleep. |
| **Sleep-cycle bedtimes** | Suggests bedtimes that line up with whole 90-min sleep cycles before 7:00 (e.g. 21:45 / 23:15), plus an optional wind-down reminder. | Waking at the end of a cycle avoids the groggy, hit-by-a-truck feeling. |
| **A reason to get up** | Each evening you write one thing you're looking forward to. It's the first thing you see in the morning. | Having something to look forward to makes getting up feel like your choice. |
| **Kind morning ritual** | Water, daylight, a 1-minute guided breathing exercise with soft haptics, a stretch. No math puzzles, no shaking, no guilt. | These are the fastest ways to clear grogginess without coffee. |
| **Consistency & streak** | Same time every day (weekends too, by default) with a gentle streak counter. | A steady wake time trains your body clock, so 7:00 starts to feel natural. |
| **Fall-asleep sounds** | Optional soft rain that fades out over 30 minutes. | Helps you fall asleep sooner, so you get more of those cycles. |
| **Backup alarm** | Uses Apple's **AlarmKit**, so a soft chime alarm rings even if the app is closed, the phone is on Silent, or Focus is on. Normally at 7:00; while Nightstand mode is on it moves to 7:10 so it doesn't talk over Claude. Tapping **I'm awake** opens the morning ritual. | You're never late, even if you forget Nightstand mode. |
| **Peaceful only** | Dark mode always, warm amber/ember/rose colours, and three quiet, soft 8-bit style UI sounds. Nothing loud, harsh or clanky. | Calm in, calm out. |

## Nightly routine (about 30 seconds)

1. Open GentleWake and type tomorrow's little reason to get up.
2. Plug the phone in, screen up, on your nightstand.
3. Tap **Start Nightstand mode**. You can lock the phone; the sunrise sound still plays. Leave it unlocked if you want the light too.
4. Wake up with the sunrise, tap **I'm awake**, and do the morning ritual.

## Install it on your iPhone

You need a **Mac with Xcode 26 or newer** and an **iPhone on iOS 26 or newer** (AlarmKit was added in iOS 26).

1. Download this folder to your Mac and double-click `GentleWake.xcodeproj`.
2. In Xcode, click the **GentleWake** project → **GentleWake** target → **Signing & Capabilities**:
   - **Team**: choose your Apple ID (Xcode → Settings → Accounts → add it if missing; a free account works).
   - **Bundle Identifier**: change `com.CHANGEME.gentlewake` to something unique, e.g. `com.yourname.gentlewake`.
3. Plug your iPhone in with a cable and pick it as the run destination at the top of Xcode.
4. On the iPhone, turn on **Settings → Privacy & Security → Developer Mode** (it restarts the phone).
5. Press **▶ Run**. If the iPhone says "Untrusted Developer", go to **Settings → General → VPN & Device Management** and trust your Apple ID.
6. In the app, allow **Alarms** (and Notifications if you turn on the wind-down reminder).

> With a **free** Apple ID, apps you install yourself stop working after 7 days. Plug in and press Run again to renew. A paid Apple Developer account ($99/year) lasts a year and lets you use TestFlight.

## Good to know

- **Make Claude's voice sound human:** on your iPhone go to **Settings → Accessibility → Spoken Content → Voices → English** and download **Zoe (Premium)** or **Ava (Premium)**. GentleWake picks the best female voice installed automatically; use **Test voice** in the app to check. Without a Premium/Enhanced voice it sounds more robotic.
- Everything except tomorrow's note lives in the **settings sheet** (slider icon, top right): wake time, days, sunrise length, soundscape, Claude's voice (you can pin one so it's the same every morning), bedtime and wind-down.
- Using **VoiceOver or Switch Control**? "I'm awake" becomes a normal button, no hold needed. **Reduce Motion** swaps movement for gentle fades.
- Keep your **phone volume** at about half or more at night so you can hear Claude. Nightstand mode reminds you if it's too low.
- **The sunrise and Claude's voice need Nightstand mode.** iOS doesn't let apps brighten the screen or play sound in the background unless they're already running. That's why Nightstand mode exists. The AlarmKit backup alarm doesn't need it.
- Keep the phone **charging** overnight. The screen stays on but pure black, which uses very little power on OLED iPhones. The app warns you if it isn't plugged in.
- Set **peak volume** lower than you'd think. The slow rise does the work.
- To change the alarm sound, edit `tools/make_assets.py` and run `python3 tools/make_assets.py` (needs `numpy` and `Pillow`). It regenerates `gentle_wake.wav`, the UI sounds and the app icon.

## Automatic build check

Every push that changes the app runs `.github/workflows/gentlewake-ios.yml` on a GitHub macOS machine (free for public repos):

1. Compiles the app with the newest Xcode (currently Xcode 26.6) for the iOS Simulator.
2. Opens each screen in a simulated iPhone and saves screenshots to `screenshots/`.
3. Runs a live test: real sound engine and Claude's real voice for 50 seconds, failing if the app crashes.

Compiler errors show up as annotations on the commit. The screenshot mode (`-GWDemo <screen>`) only exists in Debug builds.

## Project layout

```
GentleWake/
├── GentleWake.xcodeproj
├── Info.plist                  AlarmKit permission text, background audio
├── GentleWake/
│   ├── App/                    App entry point and screen router
│   ├── Models/WakeStore.swift  Settings, streak, next-alarm maths
│   ├── Services/
│   │   ├── AlarmScheduler.swift  AlarmKit backup alarm
│   │   ├── SoundEngine.swift     Real-time soundscape synthesizer
│   │   ├── ClaudeVoice.swift     Claude's calm wake-up voice
│   │   ├── Sfx.swift             Soft UI sounds
│   │   └── BedtimeAdvisor.swift  Sleep-cycle bedtimes and wind-down reminder
│   ├── Intents/                "I'm awake" opens the morning ritual
│   ├── Views/                  Home (evening), Settings, Nightstand (sunrise + wake), Morning, Breathing, Theme (design tokens)
│   ├── Assets.xcassets         App icon and accent colour
│   ├── gentle_wake.wav         Backup alarm sound
│   └── sfx_*.wav               Soft UI sounds
└── tools/make_assets.py        Regenerates the sound and icon
```
