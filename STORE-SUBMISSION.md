# Cueo store submission

## Website and contacts

Upload **only the contents of `website/`** to the document root for `cueo.westgateithub.com`. These are plain static files. Preserve the `assets`, `privacy`, `support` and `terms` directories and enable directory indexes for `index.html`. A Flutter web build is unnecessary. Keep the app source, builds, keystores and this checklist outside the public site.

| Listing field | Value after deployment |
| --- | --- |
| Marketing URL / developer website | https://cueo.westgateithub.com/ |
| Privacy policy URL on both stores | https://cueo.westgateithub.com/privacy/ |
| Apple Support URL | https://cueo.westgateithub.com/support/ |
| Public support and privacy contact | ansil@westgateithub.co.in |
| Terms of use | https://cueo.westgateithub.com/terms/ |

Point the subdomain to the chosen static host using its DNS instructions and enable HTTPS. Open all four URLs from a signed-out browser on a different network, including direct visits to each nested page. Verify a real person monitors the mailbox, check that the support-email retention description matches your process, and review the host’s logging and retention settings. Update the privacy page if the host injects analytics, cookies or other services. The policy identifies the product as Cueo. Use the correct developer name from your enrollment in each store.

In the updated app, **Scripts or Library → Help & privacy** opens the policy, support guide and email contact. Verify those links against the deployed site on both platforms. The website’s sample rehearsal uses an illustration and never requests device permissions. Use actual device screenshots for the store listings.

## Listing copy

**Name** — Cueo  
**Apple subtitle** — Video teleprompter  
**Google Play short description** — Read a floating script while recording video on your phone.

**Description**

Bring a script into Cueo and rehearse with a live camera preview. Set the reading speed, text size and transparency, then move the script to a comfortable spot near the lens.

Record in portrait or landscape with optional microphone audio. Pause and resume a take, then review the saved video in Library. The script and controls stay out of the finished video. Share a copy using your phone’s share sheet.

Write and edit scripts in the app or import a Word DOCX or UTF-8 text file. Scripts and takes are stored in local app storage. No account is required.

**Review notes** — On Scripts, select the welcome script. In Rehearse, allow camera access and try the reader. Use Adjust to change the text or camera settings, then Create to record a short take. Allow microphone access for sound. Stop, open Library, play the take and try the share sheet. No demo credentials are needed. Contact the reviewer privately through the relevant console fields.

## App Store Connect

- Enter the support and privacy URLs, review contact details, app description, screenshots, age rating, category, pricing and availability. Check any territory-specific developer declarations in the account. [App Store review preparation](https://developer.apple.com/app-store/review/)
- Complete App Privacy for the shipping binary and its third-party SDKs. Scripts, microphone audio and camera frames processed only on-device are distinct from data transmitted off-device. Evaluate user-directed exports and optional email support using Apple’s definitions. [App privacy details](https://developer.apple.com/app-store/app-privacy-details/)
- On a Mac, verify the production bundle ID and signing team, archive with the supported Xcode SDK, validate privacy manifests and required-reason APIs for the app and SDKs, and test the signed build on a real iPhone. Upload to App Store Connect and select the reviewed build. [Upload builds](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/)

## Google Play Console

- Confirm ownership of the application ID before the first upload. The Android release build currently uses the debug signing configuration in `android/app/build.gradle.kts`. Configure a private upload key and Play App Signing, keep credentials outside source control, and build the production Android App Bundle with `flutter build appbundle --release`. [Android app signing](https://developer.android.com/studio/publish/app-signing)
- Supply actual phone screenshots, launcher icon, feature graphic, listing copy and support email. Complete privacy, Data safety, app access, ads, content rating, target audience and other declarations shown for the account. Verify the release manifest, SDKs, target API and behavior before answering. [Prepare your app for review](https://support.google.com/googleplay/android-developer/answer/9859455) · [Data safety guidance](https://support.google.com/googleplay/android-developer/answer/10787469)
- Check any account-specific testing and production-access requirements in Play Console. Test recording with and without audio, interruptions, save/retry, playback, external sharing, and the website links on a physical Android phone before rollout.

## Privacy review references

During the website work, the project added speech recognition, gallery export and screen-awake packages. The app source inspected for these pages used the camera recorder and system share sheet. Before submitting the final binary, check whether speech recognition or gallery export has since been enabled. For speech, confirm whether audio can leave the device, which service receives it, and what permissions and user controls apply. For gallery exports, document the separate copy and how users can remove it. Update the policy, support guide, platform purpose strings and store disclosures to match the release.

Apple requires an accessible policy link inside the app and in its metadata. Google Play requires an accessible public policy and an in-app policy link or text. The stores’ privacy questionnaires are separate from the published policy. Recheck all declarations when adding accounts, new SDKs, hosted services or analytics. [Apple review guidelines](https://developer.apple.com/app-store/review/guidelines/) · [Google Play User Data policy](https://support.google.com/googleplay/android-developer/answer/10144311)

## Website illustration

`website/assets/rehearsal.webp` is a built-in ImageGen illustration for the homepage sample reader. Generation prompt:

> Editorial portrait for a sample teleprompter camera preview: vertical 4:5 photo, friendly young adult South Asian woman creator with short wavy dark bob, warm brown skin, wearing a matte cobalt blue shirt, addressing the camera mid-sentence from a home recording studio. Head and shoulders, full head in upper half with generous headroom, torso and shirt fill the lower third for a future script overlay. Soft daylight from the left, dusty pale blue plaster wall with modest natural shadows, subtle film grain, thoughtfully composed, candid expression, realistic photography. Only the photo, no text, frames, icons or graphics.
