# Creates BolKitab's Android upload key and sets the GitHub secrets that
# .github/workflows/release.yml needs. Run it yourself: it asks for a password
# and handles private keys. Safe to run again; an existing keystore is reused.
#
#   pwsh tool/setup_release_secrets.ps1 -AscKeyPath C:\path\to\AuthKey_XXXX.p8
param(
    # The App Store Connect API key (.p8) that Voice Notes uses. Omit to skip iOS.
    [string]$AscKeyPath,
    [string]$KeyDir = "$HOME\SynologyDrive\development\credentials\android\bolkitab"
)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$repo = 'amitrke/bolkitab'

$keytool = (Get-Command keytool -ErrorAction SilentlyContinue).Source
if (-not $keytool) { $keytool = "$env:ProgramFiles\Android\Android Studio\jbr\bin\keytool.exe" }
if (-not (Test-Path $keytool)) { throw 'keytool not found. Install a JDK or Android Studio.' }

# Android upload key
$keystore = Join-Path $KeyDir 'upload-keystore.jks'
$secure = Read-Host 'Keystore password (6+ characters; save it in your password manager)' -AsSecureString
$env:BOLKITAB_KEY_PASSWORD = ConvertFrom-SecureString $secure -AsPlainText
try {
    if (-not (Test-Path $keystore)) {
        New-Item -ItemType Directory -Force $KeyDir | Out-Null
        & $keytool -genkeypair -keystore $keystore -alias upload -keyalg RSA -keysize 2048 `
            -validity 10000 -dname 'CN=BolKitab, O=Subnext' `
            -storepass:env BOLKITAB_KEY_PASSWORD -keypass:env BOLKITAB_KEY_PASSWORD
    }
    # Fails here, before anything is uploaded, if the password is wrong.
    & $keytool -list -keystore $keystore -alias upload -storepass:env BOLKITAB_KEY_PASSWORD | Out-Null
    [Convert]::ToBase64String([IO.File]::ReadAllBytes($keystore)) |
        gh secret set ANDROID_UPLOAD_KEYSTORE_BASE64 -R $repo
    $env:BOLKITAB_KEY_PASSWORD | gh secret set ANDROID_UPLOAD_KEYSTORE_PASSWORD -R $repo
    $env:BOLKITAB_KEY_PASSWORD | gh secret set ANDROID_UPLOAD_KEY_PASSWORD -R $repo
} finally {
    Remove-Item Env:\BOLKITAB_KEY_PASSWORD
}

# Google Play: a key of this repository's own for the shared release account.
if (Get-Command gcloud -ErrorAction SilentlyContinue) {
    $json = Join-Path ([IO.Path]::GetTempPath()) "play-$([guid]::NewGuid()).json"
    try {
        gcloud iam service-accounts keys create $json `
            --iam-account=play-release@subnext-play-release.iam.gserviceaccount.com `
            --project subnext-play-release
        Get-Content -Raw $json | gh secret set PLAY_SERVICE_ACCOUNT_JSON -R $repo
    } finally {
        if (Test-Path $json) { Remove-Item $json }
    }
} else {
    Write-Warning 'gcloud not found: PLAY_SERVICE_ACCOUNT_JSON not set. See docs/RELEASING.md.'
}

# TestFlight
if ($AscKeyPath) {
    Get-Content -Raw $AscKeyPath | gh secret set APP_STORE_CONNECT_API_KEY_P8 -R $repo
} else {
    Write-Warning 'No -AscKeyPath: APP_STORE_CONNECT_API_KEY_P8 not set.'
}

gh secret list -R $repo
Write-Host "Back up $keystore together with its password."
