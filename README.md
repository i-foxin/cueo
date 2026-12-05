# Cueo Teleprompter

A teleprompter for iOS and Android that scrolls and highlights the script as you speak, while the camera records a clean video without the script in it.

| | |
|---|---|
| App ID (Android and iOS) | `com.westgateithub.cueo` |
| Name on the home screen | Cueo |
| Store name | Cueo Teleprompter |
| Version | set in `pubspec.yaml` (`version: 1.0.0+1`) |

## What the app does

- **Voice follow.** The phone's speech recogniser turns speech into text; `lib/voice_tracker.dart` matches it to the script, and the script scrolls to the spoken line and highlights the current word. It waits when the reader pauses, tolerates misheard words and catches up after a skipped sentence. If recognition is missing or keeps failing, the script falls back to a steady scroll and says so.
- **Auto and Manual scroll**, with speed in words per minute.
- **Notes in the script.** Text in `[square brackets]` is shown in another colour and never expected to be spoken.
- **Record.** Front or rear camera, 720p / 1080p / 4K, 24 / 30 / 60 fps, microphone on or off, countdown, pause and resume. The script card can be moved, resized, enlarged, hidden and mirrored.
- **Rehearse.** Practise without recording, with a timer, live pace, progress, paragraph skip, and a summary that can set the Auto speed to the measured pace.
- **Scripts.** Write, paste, import `.docx` / `.txt` / `.md`, search titles and text, pin, duplicate, share as text, delete with undo. Edits save as you type.
- **Library.** Takes with script name, length, date and size. Rename, favourite, save to Photos, share, delete. A player with scrubbing, 10 second skip and playback speed.
- **Adjust.** One panel over the live camera with three sections: Scroll, Text, Camera. Every change applies immediately and is remembered.

## Where data is stored

Everything is in the app's documents folder, under `prompt_studio/`:

| File | Contents |
|---|---|
| `scripts.json` | Scripts, with stable ids |
| `settings.json` | Adjust settings, card position, current script |
| `takes.json` | Name, script, length and favourite flag for each take |
| `take_<time>.mp4` / `.mov` | Recordings |
| `*.pending` | A receipt for a take whose save has not finished |

JSON files are written to a temporary file and renamed, so an interrupted write cannot truncate them. A file that cannot be read is renamed to `*.damaged-<time>` and left for recovery instead of being overwritten. A take whose move from the camera's cache fails stays listed in Library with Retry and Discard.

## Develop

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

## Release: Android

1. Create an upload key once and keep it and its passwords safe. Losing it blocks updates.

   ```sh
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Put the keystore in `android/` and create `android/key.properties` (already ignored by git):

   ```properties
   storeFile=upload-keystore.jks
   storePassword=...
   keyAlias=upload
   keyPassword=...
   ```

3. Build the bundle and upload `build/app/outputs/bundle/release/app-release.aab` to Play Console.

   ```sh
   flutter build appbundle --release
   ```

Without `key.properties` a release build is signed with the debug key so it can be installed for testing; Google Play rejects that signature.

Play Console forms: the app requests Camera, Microphone and Internet. In Data safety, declare that voice audio may be shared with the device's speech recognition provider for app functionality when voice follow is used, and that nothing is collected by the developer. A privacy policy URL is required: `https://cueo.westgateithub.com/privacy/`.

## Release: iOS

Needs a Mac with Xcode and an Apple Developer account.

1. Open `ios/Runner.xcworkspace`, select the Runner target, and choose your team under Signing & Capabilities. Register `com.westgateithub.cueo` in App Store Connect.
2. `flutter build ipa --release`, then upload `build/ios/ipa/*.ipa` with Transporter or Xcode.

`Info.plist` already has the camera, microphone, speech recognition and add-to-Photos purpose strings, and declares that the app uses no non-exempt encryption.

## Before submitting

These need a real phone and have not been verified on one:

1. Voice follow while recording. On some phones the speech recogniser and the video recorder cannot both use the microphone. Check that the script follows and that the take has clear sound, on at least one iPhone and two Android phones. If a phone cannot do both, voice follow still works in Rehearse.
2. Whether the Android speech recogniser plays its start chime into the recording when it restarts after a pause.
3. Deny, then allow, the camera, microphone and speech permissions.
4. A 10 minute recording, pause and resume, a phone call during a take, and backgrounding the app during a take.
5. Save to Photos, Share, and an import of a real `.docx`.
6. 720p, 1080p and 4K on both cameras. The player shows the real video size.

## Website

`website/` is the static site at `cueo.westgateithub.com`, including the privacy policy, support guide and terms that the stores link to. Publish it before submitting, since both stores check the privacy policy URL.
