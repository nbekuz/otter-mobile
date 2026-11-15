# Android signing (private repo backup)

Release APKs for RuStore / Google use the repo keystore so SHA-1 stays:

`D5:70:37:11:5E:DD:D8:27:2D:DA:94:C9:03:88:E8:CF:F8:5B:65:6C`

## Files

- `android/app/debug.keystore` — signing key
- `android/key.properties` — passwords / alias / path
- `.env` — Firebase / Google OAuth / API
- `client_secret_*.json` — Google Desktop OAuth JSON
- `android/app/google-services.json` — Firebase Android

## After clone

```bash
git clone https://github.com/nbekuz/otter-mobile.git
cd otter-mobile
tar -xzf secrets/local-env-backup.tar.gz
flutter pub get
flutter build apk --release
```

No need to copy `~/.android/debug.keystore`. Gradle reads `android/key.properties`.

## Restore into local Android debug store (optional)

```bash
cp android/app/debug.keystore ~/.android/debug.keystore
```

Password / alias: `android` / `androiddebugkey`
