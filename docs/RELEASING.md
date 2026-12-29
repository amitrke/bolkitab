# Releasing to testers

`.github/workflows/release.yml` sends test builds to Google Play internal testing
and TestFlight. It follows `amitrke/voice-notes`; see that repository's
`docs/RELEASING.md` for how the shared Play service account and Apple's
cloud-managed signing work. There is no production release workflow yet; see [PLAY.md](PLAY.md) for the
first release.

| Trigger | Result |
|---|---|
| push to `develop` | a test build, named `pubspec version (build number)` |
| push of tag `v1.0.0` | a test build of that version; the tag must match `pubspec.yaml` |
| manual run | same, with a choice of store and Play status (only once the workflow is on `main`) |

The build number is `github.run_number + 100` on both stores.

A store whose secrets are missing is still compiled, then skipped with a notice.

**Before the first upload:** test builds carry espeak-ng, which is GPL-3 (see
[PROTOTYPE.md](PROTOTYPE.md)).

## Play icon and screenshots

They live in `fastlane/metadata/android/en-US/images`; running the "Upload Play
listing images" workflow sends them (`.github/workflows/listing.yml`). The
listing text beside them is entered in Play Console by hand for now. The
screenshots show the story that `tool/screenshots/sample_book.py` writes, never
a real book.
`tool/icon/make_icons.py` redraws the icon.

While the app is a draft in Play, the service account also needs **Edit and
delete draft apps** on it (Users and permissions, App permissions). Without it
the images upload, then the commit fails with "The caller does not have
permission".

## One-time setup

1. Set the secrets. The script creates the Android upload key, asks for its
   password, and uploads it with the Play and App Store Connect keys:

   ```powershell
   pwsh tool/setup_release_secrets.ps1 -AscKeyPath C:\path\to\AuthKey_XXXX.p8
   ```

2. Google Play will not take an app's first bundle from the API. Run the
   workflow, download the `android-aab-N` artifact and upload it by hand under
   Internal testing, then add testers.
3. Until the app has been published once, Play accepts only draft releases. If
   the upload says so, set the repository variable `PLAY_RELEASE_STATUS` to
   `draft` and roll each build out in Play Console.
4. TestFlight: add internal testers in App Store Connect.

Repository variables (already set): `ANDROID_UPLOAD_KEY_ALIAS`,
`APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`. Optional:
`RELEASE_ANDROID` or `RELEASE_IOS` set to `false` skips that store.

The repository is public, so its Actions minutes are free.
