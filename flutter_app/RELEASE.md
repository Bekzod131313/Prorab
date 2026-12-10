# Releasing Risq (Moliya)

Bundle ID / application ID: `com.uzoratech.risq`
Version lives in `pubspec.yaml` (`version: 1.0.0+4` = name 1.0.0, build 4).
Bump the number after `+` for every upload to either store.

## One-time setup

### 1. Supabase: full account deletion
Run `../supabase_delete_account.sql` in the SQL Editor of project
`djreovvpojsiccndlgzu`. Without it, "Delete Account" in the app ends with an error.

### 2. Android upload keystore
Create it once and keep a backup of the file and both passwords somewhere safe
(a password manager). If it's lost, you can't update the app on Google Play
without going through Google's key reset process.

```bash
keytool -genkey -v -keystore ~/risq-upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Then create `android/key.properties` (gitignored, never commit it):

```properties
storePassword=<the password you chose>
keyPassword=<the password you chose>
keyAlias=upload
storeFile=/Users/<you>/risq-upload-keystore.jks
```

Without `key.properties`, release builds silently fall back to the debug key,
and Google Play rejects them.

## Building

```bash
flutter build appbundle --release   # -> build/app/outputs/bundle/release/app-release.aab
flutter build ipa --release         # -> build/ios/ipa/*.ipa
```

Upload the `.aab` in Play Console (Testing or Production → Create release).
Upload the iOS build with Xcode Organizer (open `build/ios/archive/Runner.xcarchive`)
or the Transporter app.

## Store review notes
- Give reviewers a demo login **and its PIN** (the app requires both).
- Privacy policy URL is required by both stores.
- Account deletion: Settings → Delete Account.
