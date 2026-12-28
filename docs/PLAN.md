# BolKitab plan

Written 2026-12-28. Nothing here has been built or tested yet. Figures come from vendor pages and other projects' own reports.

## Problem

Free readers can read books aloud, and Readest can also translate them. In a first try on Android, Readest's settings were correct but the page stayed in English. A [Readest issue](https://github.com/readest/readest/issues/9057) reports translation failing on Android in 0.12.26, which may be the cause. We found no free app that reliably turns an English book into natural Hindi audio. The search was not exhaustive.

## First version

- Open a DRM-free EPUB and choose where to start.
- Translate the next few paragraphs from English to Hindi.
- Turn them into speech and play them, preparing the next batch meanwhile.
- Save translations and audio, so replaying costs nothing.
- Keep books and results on the phone. No server of our own.

Not in the first version: PDFs, scans, DRM-protected books, other languages.

## Engines

The user gets all the options and picks them in settings, separately for translation and voice. On-device is the free default. The others use the user's own API key, as in Voice Notes.

| Step | On-device | With the user's own key |
|---|---|---|
| Translation | IndicTrans2 (ONNX) or Google ML Kit | Sarvam, OpenAI or Gemini |
| Voice | Piper Hindi voices via sherpa-onnx | Sarvam, OpenAI or Gemini |

- One [Android project](https://github.com/Dsyphr/App/pull/1) reports about 236 ms per English to Hindi sentence and about 443 MB of memory with IndicTrans2 200M INT8. This excludes speech.
- Sarvam lists [translation](https://www.sarvam.ai/api-pricing) at ₹20 per 10,000 characters and [voices](https://www.sarvam.ai/text-to-speech) at about ₹20 to ₹30. At an assumed 2,000 characters a page, that is about ₹8 to ₹10 a page.
- Sentence-by-sentence translation can lose context, such as who "she" is. Cloud models can translate whole paragraphs.

## Stack

Flutter, like Voice Notes, reusing its sherpa-onnx and API-key handling where it fits.

## Steps

1. **Prototype.** EPUB reading, paragraph queue, playback with background audio, and a common interface for translation and voice engines, with one of each behind it.
2. **All engines.** Add the rest of the options in the table and the settings to choose them.
3. **Phone check.** Measure translation and speech time, memory use and download size for the on-device engines on a real Android phone.
4. **Release pipeline and store listings.** Follow the Voice Notes model.

## Open questions

- Which engine should be preselected among the paid options?
- Do the model and voice licences allow use in a published app? Check each one before shipping.
- Are there trademark conflicts for "BolKitab"? Not checked.
- China mainland availability should be unchecked before release, since its AI content filings are not planned.
