# GentleWake: full game plan (for ChatGPT)

## 1. Who I am and what I want
I need to wake up at 7:00 every day. Normal alarms jolt me awake and I end up tired and annoyed. I want an iPhone app that wakes me up **happy, calm and feeling like I chose to get up**.

**Hard rules**
- Peaceful only. No loud, clanky, harsh or annoying sounds anywhere. Soft 8-bit sounds are OK, used sparingly.
- Dark mode only, with warm colours.
- Don't overbuild. Simple, beautiful, reliable.
- Claude (an AI assistant) is the character who wakes me, in a calm, natural female voice. Not robotic.

## 2. Tech setup
- Native iPhone app in **SwiftUI**, **iOS 26+**, built with **Xcode 26** on a Mac. No third-party libraries.
- **AlarmKit** (Apple's alarm framework for apps, iOS 26) for the backup alarm. It rings even when the app is closed, on Silent, or in Focus.
- **AVAudioEngine** generates the soundscapes live in code, so there are no music files.
- **AVSpeechSynthesizer** for Claude's voice. It automatically picks the best installed English female voice and prefers Premium/Enhanced voices.
- **UserNotifications** for an optional wind-down reminder.
- Code is on GitHub: `alexandermsafar-lab/roblox-ai`, branch `claude/cool-pasteur-pf898f`, folder `GentleWake/`.

## 3. How the app works (user flow)
1. **Evening (Home screen):** I check my wake time (7:00, every day), pick a soundscape and type one thing I'm looking forward to tomorrow. The app suggests a bedtime that fits whole 90-min sleep cycles (e.g. 21:45 or 23:15).
2. **Bedtime:** I put my phone on the charger and tap **Start Nightstand mode**. Claude softly says goodnight. The screen goes black with a dim red clock, and optional rain sounds fade out over 30 min.
3. **Sunrise (6:30–7:00, adjustable 10–45 min):** the screen slowly glows from deep red to orange to warm amber, and a soundscape (dawn birds, warm chimes, ocean or rain) fades in from total silence.
4. **7:00:** Claude starts talking to me calmly. It repeats every 30–50 seconds and gently gets more encouraging, never louder or harsher, until I **press and hold "I'm awake" for 2 seconds**. The music goes quieter while Claude speaks.
5. **Safety net:** while Nightstand mode is on, the AlarmKit backup alarm (a soft chime) moves to 7:10. Without Nightstand mode it rings at 7:00. Stopping it opens the morning screen.
6. **Morning screen:** greeting, my "reason to get up" from last night, then a short checklist: water, daylight, 1-min guided breathing (circle animation and soft haptics), stretch. Then "Start my day" plus a streak counter. Afterwards the normal 7:00 alarm is re-armed.

## 4. What's already built (files)
```
GentleWake/
├── GentleWake.xcodeproj
├── Info.plist                   AlarmKit permission text, background audio
├── GentleWake/
│   ├── App/GentleWakeApp.swift   App entry, forced dark mode, screen switching
│   ├── App/AppRouter.swift       Home / Nightstand / Morning screens
│   ├── Models/WakeStore.swift    Settings (UserDefaults), streak, next-alarm calc
│   ├── Services/AlarmScheduler.swift  AlarmKit: repeating + one-time backup alarm
│   ├── Services/SoundEngine.swift     Live soundscape synth, fade + ducking
│   ├── Services/ClaudeVoice.swift     Voice choice, wake-up lines, repeat loop
│   ├── Services/BedtimeAdvisor.swift  Sleep-cycle bedtimes, wind-down reminder
│   ├── Services/Sfx.swift             3 quiet UI sounds
│   ├── Intents/OpenMorningIntent.swift  "I'm awake" on the alarm opens the morning screen
│   ├── Views/HomeView.swift, NightstandView.swift, MorningView.swift,
│   │   BreathingView.swift, Theme.swift (colours, cards, hold-to-confirm button)
│   ├── gentle_wake.wav, sfx_tap.wav, sfx_check.wav, sfx_complete.wav
│   └── Assets.xcassets (sunrise app icon)
└── tools/make_assets.py         Generates the sounds and icon
```

## 5. Design system
**Mood:** a candle-lit room at dawn. Calm, soft, rounded, lots of breathing room.

| Name | Hex | Use |
|---|---|---|
| Night | `#120D0F` | Background everywhere |
| Card | `#FFD1AD` at 6.5% opacity | Cards |
| Amber | `#FFA34D` | Main accent, icons, tint |
| Ember | `#ED6B3D` | Gradients, secondary accent |
| Rose | `#EB7A80` | Hearts, gentle warnings |
| Plum | `#4D2138` | Deep gradient tone |
| Cream | `#FFEDD6` | Main text |
| Sage | `#A8CC8F` | Done / success |
| Ink | `#290F14` | Text on amber buttons |

- **Font:** SF Pro Rounded for titles, headlines and the clock. The clock is ultralight and large (76–88 pt).
- **Shapes:** cards with 24 pt continuous corners, capsule buttons, 16 pt side padding.
- **Main button:** amber to ember gradient with Ink text.
- **Motion:** slow and soft. Ease-in-out 0.4–1.2 s, a sunrise that changes every second, a "breathing" sun icon.
- **Sounds:** triangle-wave 8-bit blips, low-passed, about −10 dB peak, under 1 second. Only three of them: tap, check, complete.
- **Sunrise colours:** black → `#240A0A` → `#7A1A12` → `#D95C24` → `#FF9E52`. It never turns cold white.

## 6. Claude's wake-up script (current)
- First line: "Good morning. It's 7:00. It's Claude. There's no rush. Take a slow, deep breath, and let yourself wake up gently."
- Then these lines repeat:
  1. "Hey, it's Claude again. The light is coming up. Try wiggling your fingers and toes."
  2. "It's 7:04. Open your eyes for a moment, and look at the warm light in the room."
  3. "Remember, today you're looking forward to [my note]. It's waiting for you."
  4. "Let's sit up now. Slowly. Feet on the floor. You're doing great."
  5. "I'll stay with you until you're up. When you're ready, press and hold the I'm awake button."
  6. "Still with me? A glass of water is just a few steps away. Let's go get it."
  7. "It's 7:08. Big stretch, arms up high. Your morning is starting, and it's yours."
- When I confirm I'm awake: "There you are. Good morning. I'm really glad you're up."
- At bedtime: "Goodnight. Sleep well. I'll wake you gently at 7:00."

## 7. Known iOS limits (don't try to work around these)
- The sunrise and Claude's voice only work while **Nightstand mode stays open** overnight. iOS doesn't let apps light the screen or speak in the background otherwise. Background audio keeps the app alive with the screen locked.
- The AlarmKit backup alarm can only play a sound file (max 30 s), not live speech.
- Apps can't change the phone's system volume. The app only reminds me if it's low.
- A natural voice needs a downloaded Premium voice: Settings → Accessibility → Spoken Content → Voices → English → Zoe or Ava (Premium).
- With a free Apple ID the app has to be reinstalled from Xcode every 7 days. A paid account ($99/yr) lasts a year.
- The code was written without Xcode available, so it hasn't been compiled yet. The first build may need small fixes.

## 8. What I want from you, ChatGPT
Please help in this order:

1. **Polish the design.** Using the design system above, suggest specific SwiftUI improvements for each screen (Home, Nightstand, Morning, Breathing): spacing, hierarchy, typography, subtle animations, empty states. Keep it calm and minimal and don't add features.
2. **Improve Claude's script.** Rewrite the wake-up lines so they sound warm, natural and human when spoken by iOS text-to-speech: short sentences, natural pauses, no awkward words. Give about 12 lines that slowly build from "gently surfacing" to "let's get up", never pushy or guilt-trippy. Also write 3 goodnight lines and 3 "you're up" lines.
3. **Review the plan** for anything that would make waking up even easier without adding complexity or loud sounds. Rank ideas by impact versus effort.
4. **Write me a perfect prompt** I can give back to Claude to apply your suggestions to the code.
5. **Give me a first-build checklist:** how to open the project in Xcode, set signing, install on my iPhone, and what to do with common build errors.

**Rules for your answer:** peaceful only, no loud or harsh sounds, dark mode only, warm colours, don't overbuild, keep everything compatible with SwiftUI and iOS 26.

## 9. Test checklist (for me after installing)
- [ ] Alarm permission granted and Home shows "Backup alarm set"
- [ ] "Test voice" sounds natural (Premium voice installed)
- [ ] Nightstand mode: screen black, red clock dim, rain fades out
- [ ] Do a test run: set the alarm 15 min ahead with a 10-min sunrise, lock the phone and check the sound rises
- [ ] At alarm time Claude speaks and repeats until I hold "I'm awake"
- [ ] Morning screen shows my note, and the checklist and breathing work
- [ ] Exit Nightstand mode early, then check the 7:00 alarm still rings the next day
- [ ] No sound in the app is loud or harsh
