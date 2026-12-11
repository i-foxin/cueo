# Google Play listing for Cueo Teleprompter

Paste these into Play Console. Files to upload are in this folder.

## Create app

| Field | Value |
|---|---|
| App name | Cueo Teleprompter |
| Default language | English (United States) |
| App or game | App |
| Free or paid | Free |
| Package name | `com.westgateithub.cueo` (set by the uploaded bundle) |

## Main store listing

**Short description** (80 characters max)

```
A teleprompter that follows your voice. Read naturally and record clean video.
```

**Full description**

```
Cueo Teleprompter scrolls your script as you speak and lights up each word as you say it, so you can look into the lens and talk at your own pace.

THE SCRIPT FOLLOWS YOUR VOICE
Start reading and Cueo keeps up. Pause for a breath and it waits. Skip a line and it finds you again. Prefer a steady scroll? Switch to Auto and set your speed, or scroll by hand.

RECORD A CLEAN TAKE
The script floats over the camera near the lens, and it never appears in your video. Use the front or rear camera, choose 720p, 1080p or 4K, and pause and resume while you record.

REHEARSE FIRST
Practise without recording. Cueo times you, shows your reading pace and lets you use that pace as your scroll speed.

WRITE, PASTE OR IMPORT
Write scripts in the app, paste from the clipboard, or import Word (.docx) and text files. Add notes to yourself in [square brackets]. They show in another colour and Cueo never waits for you to say them.

MAKE IT YOURS
Change text size, line spacing and background. Move and resize the script. Mirror the text for teleprompter glass.

YOUR TAKES, YOUR PHONE
Scripts and videos stay on your phone. No account, no ads, no tracking. Save takes to Photos or share them when you are ready.

Voice follow uses your phone's speech recognition. Accuracy depends on your phone, language and surroundings.
```

**Graphics**

| Asset | File |
|---|---|
| App icon, 512 × 512 | `icon-512.png` |
| Feature graphic, 1024 × 500 | `feature-graphic-1024x500.png` |
| Phone screenshots | `screenshots/1-…` to `5-…` (emulator captures; replace with real-phone captures when you can) |

**Category and contact**

| Field | Value |
|---|---|
| Category | Video Players & Editors |
| Tags | Teleprompter, Video recording |
| Email | ansil@westgateithub.co.in |
| Website | https://cueo.westgateithub.com/ |
| Privacy policy | https://cueo.westgateithub.com/privacy/ |

## App content

These are declarations you make to Google; check each against the facts before you submit.

| Section | Answer |
|---|---|
| Privacy policy | https://cueo.westgateithub.com/privacy/ |
| App access | All functionality is available without special access |
| Ads | No, the app does not contain ads |
| Content rating | Category: Utility, Productivity, Communication or Other. No to every content question (violence, sexuality, language, drugs, gambling, user-to-user communication, location sharing, purchases) |
| Target audience | 13 and over. Not designed for children |
| News app | No |
| Government app | No |
| Financial features | None |
| Health | None |

**Data safety**

- Does the app collect or share any of the required user data types? **Yes**
- Is all data encrypted in transit? **Yes**
- Account creation: the app has **no accounts**
- Data type: **Audio → Voice or sound recordings**
  - Collected: **No** (the developer never receives it)
  - Shared: **Yes**, with the phone's speech recognition provider, only while voice follow is on
  - Purpose: **App functionality**
  - Processed ephemerally; the user can avoid it by choosing Auto or Manual scroll
- Videos and scripts: stored only on the device, so **not collected and not shared**

If your phone's speech service is the on-device system service, Google treats that transfer as exempt from "sharing". Declaring it is the cautious choice.

**Permissions used:** Camera, Microphone, Internet.

## Release

1. Testing → Internal testing → Create release → upload `build/app/outputs/bundle/release/app-release.aab`.
2. Let Google manage the app signing key (Play App Signing) when asked.
3. Release notes:

```
First release of Cueo Teleprompter: voice follow, rehearsal, clean camera recording and a script library.
```

4. Personal developer accounts created after November 2023 must run a closed test with at least 12 testers for 14 days before Google allows a production release.

## Internal testing (live)

- Release 1.0.0 (1) published to internal testing on 5 December 2026.
- Testers: email list "Cueo testers" in Play Console.
- Join link: https://play.google.com/apps/internaltest/4698702622499296521
- Website and privacy policy are served from the Westgate VPS (`/var/www/cueo`, nginx site `cueo.westgateithub.com`).

## Production (submitted)

- Release 1.0.0 (1) sent to Google for review on 5 December 2026: 177 countries plus rest of world, full rollout.
- Managed publishing is off, so the app goes live as soon as Google approves it.
- Store images are declared as created or edited with AI.

## Live and updates

- 1.0.0 (1) approved and live on 11 Dec 2026: https://play.google.com/store/apps/details?id=com.westgateithub.cueo (IARC Global Rating ID bfd8dc87-3c48-8b4b-8660-3fd753b0f7ca).
- 1.0.1 (2) sent for review 11 Dec 2026, full rollout: voice follow keeps working while the camera records sound.
