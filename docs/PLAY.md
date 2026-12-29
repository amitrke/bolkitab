# Play Console answers

Answers for the first production release. Nothing has been sent for review.

Entered and saved in Play Console on 29 December 2026: privacy policy, ads,
sign in details, target audience (13-15, 16-17, 18+), advertising ID,
government, financial, health, data safety, content rating, app category and
contact email.
The store listing is saved too, with its graphics not labelled as AI-made.

The foreground service declaration is saved too, so no declaration is waiting.

| Item | Answer |
|---|---|
| Privacy policy | `https://amitrke.github.io/bolkitab/privacy/` (live) |
| App category | Books & Reference |
| Ads | No |
| Sign in details | No account. All functionality is available without special access. The NVIDIA translator is optional and uses the user's own key (judgement) |
| Content rating | "All other app types". Online content: yes (machine-translated text). Every content and feature question: no. Rated 3+ on Google Play and IARC generic |
| Target audience | 13 and over (judgement) |
| Advertising ID | No. The release manifest has no `AD_ID` permission |
| Government app | No |
| Financial features | None |
| Health features | None |

## Data safety

Collects data: yes. Encrypted in transit: yes. Accounts: none. Deletion
requests: not offered, as the developer receives nothing.

| Type | Collected | Shared | Required | Purpose | Why |
|---|---|---|---|---|---|
| Device or other IDs | yes | no | yes | Analytics | ML Kit's per-installation identifier |
| App info and performance: diagnostics, other performance data | yes | no | yes | Analytics | ML Kit |
| App activity: other user-generated content | yes | no | no, only with the NVIDIA translator | App functionality | Book passages sent to NVIDIA with the user's key, at the user's choice (judgement) |

Source for ML Kit: <https://developers.google.com/ml-kit/android-data-disclosure>.

## Foreground service: media playback

"BolKitab reads a book aloud. Playback, and preparing the next paragraphs, goes
on with the screen off, with play, pause and skip in the notification." Play
asks for a link to a short video showing this. The video (no sound) is on
YouTube as unlisted; the link is entered in Play Console and left out here.

## Before production

- Done: the latest internal testing build (`b46935b`) reads aloud properly on
  a real Android or iOS phone, as reported on 29 December 2026. Still worth
  trying: background playback with the screen locked. Gemma and the Priyamvada
  voice have not been confirmed on a phone.
- Licences: see "Must settle before any release" in
  [PROTOTYPE.md](PROTOTYPE.md).
- The first release is made by hand in Play Console: internal testing, then
  "Promote release" to Production.
- A contact email is required on the store listing.
- The name "BolKitab" has not been checked for trademarks.
