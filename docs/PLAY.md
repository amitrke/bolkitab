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

- The store description in the repository now covers languages, PDF and reading
  without a voice. Play Console still has the one for build 115; update it only
  if a later build is the one released.

- Test the build without the downloadable voices on a real phone, including
  background playback with the screen locked. The build before it (`b46935b`)
  read aloud properly, as reported on 29 December 2026. Gemma has not been
  confirmed on a phone.
- A phone with no Hindi voice stops at the setup screen until one is added in
  the phone's settings.
- Licences: see [PROTOTYPE.md](PROTOTYPE.md#licences).
- The first release is made by hand in Play Console: internal testing, then
  "Promote release" to Production.
- A contact email is required on the store listing.
- The name "BolKitab" has not been checked for trademarks.
