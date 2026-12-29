# Play Console answers

Proposed answers for the first production release. Nothing here has been
entered in Play Console yet. Check the ones marked "judgement".

| Item | Answer |
|---|---|
| Privacy policy | `https://amitrke.github.io/bolkitab/privacy/` (not live yet) |
| App category | Books & Reference |
| Ads | No |
| Sign in details | No account. All functionality is available without special access. The NVIDIA translator is optional and uses the user's own key (judgement) |
| Content rating | Reference or utility app; no violence, sex, drugs, gambling, user interaction or sharing. Users open their own books |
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
asks for a link to a short video showing this; none is recorded yet.

## Before production

- Listen to a chapter on a real phone, with the phone's voice, and try
  background playback. Gemma and the Priyamvada voice have never run on one.
- Licences: see "Must settle before any release" in
  [PROTOTYPE.md](PROTOTYPE.md).
- The first release is made by hand in Play Console: internal testing, then
  "Promote release" to Production.
- A contact email is required on the store listing.
- The name "BolKitab" has not been checked for trademarks.
