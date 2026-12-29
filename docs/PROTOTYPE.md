# Prototype (step 1)

Open a DRM-free EPUB, tap a paragraph, and hear it and what follows in Hindi.
The next three paragraphs are translated and spoken while the current one plays.
Translations and audio are saved on the phone.

| Interface (`lib/engines/engine.dart`) | Engine behind it |
|---|---|
| `TranslationEngine` | Google ML Kit, on the phone (`hi` model, about 30 MB) |
| `VoiceEngine` | Piper `hi_IN-pratham-medium` through sherpa-onnx (about 65 MB) |

Neither model is in the app. It lists both downloads and fetches them when you
tap **Download**.

## Verified on 2026-12-28

On an Android 16 (API 36) x86_64 emulator, with the release build unless said:

- `flutter analyze` and `flutter test` pass (the tests use fake engines).
- Both models download, and a 2.8 MB commercial EPUB (18 chapters, 2,517
  paragraphs) is translated to Hindi and played.
- With the screen off, reading carried on through 12 short paragraphs in about
  50 seconds, as a foreground media service with a media notification.
- Pause, play, next, previous and stop media keys work with the screen on; play
  and pause also work with it off, sent through Android's media service.

The release build needs `android/app/proguard-rules.pro` and
`android/app/src/main/res/raw/keep.xml`. Without them translation fails, and
background playback fails with no message on screen.

The screens use Voice Notes' theme (`lib/ui/theme.dart`). The download, reader,
chapter sheet and notification were checked on the emulator, and the reader in
dark mode. A new book opens at its own start-of-text mark, or else at a heading
such as Prologue or Chapter.

## Gemma translator (experimental)

Android only, on 64-bit ARM with Android 11 or later: Gemma 4 E2B through
`flutter_edge_ai`, chosen with the translate button, about 2.6 GB to download.
Each paragraph is sent with the three before it, so it can tell who is speaking.
On a PC, with context, it got the speaker's gender right in 38 of 40 runs; it
also misspelt names and made grammar mistakes. **Not yet run on a phone**: the
emulator is x86_64, which the runtime does not ship for, so download, loading,
speed, memory and playback with the screen off are all unverified.

## NVIDIA translator (your own key)

Chosen with the translate button, on any phone. Calls NVIDIA's hosted
chat completions with the same context as Gemma; the default model is Nemotron 3.5
Super, and the name is editable. The key stays in the
phone's secure storage and out of backups. NVIDIA's free access is for trial
use. A test with a real key on a PC: about 6 s for ten short paragraphs, good
grammar, and wrong gender when it is only revealed in later text. Not tried in
the app.

## People in the book

With a translator that takes instructions (Gemma, NVIDIA), each block of ten
paragraphs is first read for its people: name, Hindi spelling and gender. The
list is kept per book in the app's files, grows as you listen, and only the
people named near a paragraph are sent with it. The first spelling stays. The
people button corrects or removes an entry, which later scans do not undo.

Tried with NVIDIA on 20 short paragraphs: names and genders were picked up.
Titles such as "the doctor" become separate entries from "Dr. Sharma". Not
tried with Gemma, on a real book, or on a phone.

## Known gaps

- Reopening the app restores the place but shows the top of the chapter until
  you press play.

Test builds: see [RELEASING.md](RELEASING.md).

## Must settle before any release

- **espeak-ng licence.** Piper voices need espeak-ng, which is GPL-3.
  sherpa-onnx 2.x removed it, so the app pins 1.13.8, which still includes it.
  Shipping that way puts GPL obligations on the app, and GPL is widely held to
  conflict with the App Store's terms. Choices: accept it (Android only, with
  source published), replace the Hindi text-to-sounds step on sherpa-onnx 2.x,
  or use a different on-device voice, such as the phone's own.
- Licence of the Piper voice itself, and ML Kit's terms.

## Not verified

- **Nothing was run on a real phone.**
- How the Hindi sounds: playback was checked from Android's audio state, not by
  listening.
- Interruptions (a call, another player, unplugging headphones).
- iOS was not built (needs a Mac). The deployment target is raised to 15.5 for
  ML Kit.
- Speed, memory use and battery (step 3). The universal release APK, with every
  CPU type, is about 170 MB.
