# Signed releases

You need this only to publish the game. Test builds work without it.

## 1. Make a release key, once

Run this on your own computer (it needs Java). Choose a strong password with only letters and numbers.
Use the same password for the keystore and the key.

```bash
keytool -v -genkey -keystore neza-release.keystore -alias neza -keyalg RSA -keysize 2048 -validity 10000
```

Save the file and the password in two safe places, outside this repository.
If you lose them, you may not be able to update the published game.

## 2. Save it in GitHub Secrets

Open **Settings > Secrets and variables > Actions > New repository secret** and add:

| Name | Value |
|---|---|
| `RELEASE_KEYSTORE_BASE64` | Output of `base64 -w0 neza-release.keystore` (on a Mac: `base64 -i neza-release.keystore`) |
| `RELEASE_KEYSTORE_USER` | `neza` |
| `RELEASE_KEYSTORE_PASSWORD` | Your password |

## 3. Publish a version

```bash
git tag v0.2.0
git push origin v0.2.0
```

The **Android** workflow builds the signed APK and AAB. Find them under **Artifacts** in that run.
The AAB is the file for Google Play.

The app id is `com.nezapurobarrio.game`. It cannot change after the first upload to Google Play.

## Update test builds without uninstalling

The test builds need one key that never changes. It lives in the secret `DEBUG_KEYSTORE_BASE64`.
Save it once under **Settings > Secrets and variables > Actions > New repository secret**. The value is
the whole Base64 text of the keystore. Keep a copy of the key outside this repository.

The build log shows the fingerprint of the key under **Load the debug keystore**. The key made for this
project starts with `82:59:84:90:01:EA`.

If you lose it, make a new one. Then you have to uninstall the game once more, which deletes the saved game.
It must use these exact values, because the build expects them:

```bash
keytool -genkeypair -keystore debug.keystore -storepass android -keypass android \
  -alias androiddebugkey -keyalg RSA -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
```

Never use the release key for this.
