# Sending new versions (Firebase App Distribution, free)

Do parts 1 to 3 once, in order. You type every password yourself.

## 1. Make the permanent key (once)

In your own PowerShell window:

```powershell
powershell -ExecutionPolicy Bypass -File C:\Users\Musid\Desktop\AliEducation\cashbook_app\make-key.ps1
```

- It asks for a new password twice. Write it down. Never send it in chat.
- Copy `cashbook.jks` (in the `cashbook-key` folder in your user folder) to a safe place.
- Keep the SHA1 line it prints. It is not secret.

**Without the key and its password, no new version can be installed over the old one.**

## 2. Tell Google about the key

At console.cloud.google.com, in the same project as the Drive backup:
**Google Auth Platform → Clients → Create client → Android**, package
`com.abulhasan.cashbook`, and the SHA1 from part 1. Keep the old client.

## 3. Set up Firebase

1. Open console.firebase.google.com and add Firebase to that **same** Google Cloud
   project. Read and accept the terms yourself. Google Analytics is not needed.
   Stay on the free Spark plan; no card.
2. Add an **Android app** with package `com.abulhasan.cashbook`.
3. Download `google-services.json` and put it in `cashbook_app\android\app\`.
4. Turn on the **Firebase App Testers API**:
   console.cloud.google.com/apis/library/firebaseapptesters.googleapis.com
5. In Firebase, open **App Distribution** and press **Get started**.

## Moving a phone to the new key (once)

A phone that has the test version cannot take the new key over it.
**First back up** (☰ → Backup and Restore → Back up now, and also Save a copy).
Check both worked. Then remove the app, install the new one, and restore.

## Each new version

1. Raise the number after `+` in `pubspec.yaml` (`1.0.0+1` → `1.0.0+2`).
2. Build: `flutter build apk --release`. It must **not** warn about a missing
   `key.properties` or `google-services.json`.
3. In Firebase → App Distribution, upload
   `build\app\outputs\flutter-apk\app-release.apk`, add the tester's email and
   press **Distribute**. Try each version on your own phone before adding your brother.

## What your brother does

- First time: open the invitation email (it lasts 30 days), sign in with Google,
  accept, download and install. Android asks once to allow installing.
- When the app first starts it shows Google's box, "Enable testing features".
  He taps **Enable** and signs in once.
- Later: he gets an email. When he next starts the app it offers the new
  version, and he taps to install. "Start" means a fresh start, so it may not
  show until the app has been closed.

A version stays downloadable for 150 days. Installing a version over the app
keeps the entries. Never tell him to remove the app without a backup first.
