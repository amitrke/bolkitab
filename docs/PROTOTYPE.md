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

- `flutter analyze` and `flutter test` pass. The tests use fake engines; they
  cover EPUB parsing, the DRM refusal, the paragraph queue and its cache, the
  model download and unpacking, and the download card.
- The Android debug build installs and starts on an Android 16 (API 36) x86_64
  emulator, lists the two downloads, and opens a sample EPUB.
- The release build also starts, after adding `android/app/proguard-rules.pro`:
  without it the code shrinker broke the ML Kit plugin.
- A 2.8 MB commercial EPUB opens: 18 chapters, 2,517 paragraphs.

## Not verified

- **Nothing was run on a real phone.**
- **The Piper voice was not downloaded** (the ML Kit model is on the emulator,
  but was never used), so real translation, speech, playback, background
  audio, the notification controls and interruptions have not run anywhere.
- iOS was not built (needs a Mac). The deployment target is raised to 15.5 for
  ML Kit.
- App size. The universal release APK, with every CPU type, is about 172 MB.
- Speed, memory use and battery (step 3).
- Licences of the Piper voice and ML Kit's terms for a published app.
