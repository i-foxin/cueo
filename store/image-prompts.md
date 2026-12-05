# ChatGPT image prompts for the Cueo Teleprompter store page

For each image: start a new ChatGPT chat, attach the reference file(s) listed, paste the prompt.

Brand facts used in every prompt: near-black navy background `#070D16`, bright blue `#2F8CFF`, sky blue `#8CC4FF`, white text, clean geometric sans-serif (like Inter), no gradients louder than a soft blue glow.

Google Play rules to keep in mind:

- Screenshots must show the real app. The prompts tell ChatGPT to keep your screenshot unchanged and only add a frame, background and headline. If it redraws the screen with wrong text, regenerate.
- No "Best", "#1", "Free", prices, store badges or award laurels in any image.
- ChatGPT does not output exact store sizes. Save what it makes into `store/generated/` and the sizes below can be fixed by cropping and resizing afterwards.

| Image | Final size | ChatGPT size to ask for |
|---|---|---|
| App icon | 512 × 512 PNG, no transparency | square 1024 × 1024 |
| Feature graphic | 1024 × 500 | landscape 1536 × 1024, then crop the middle band |
| Phone screenshots | 1080 × 1920 (9:16) | portrait 1024 × 1536, then pad or crop to 9:16 |

---

## 1. App icon

**Attach:** `store/icon-512.png` and `assets/studio-mark.png`

```
Redraw the attached app icon as a polished, modern mobile app icon, square 1024 × 1024.

Keep the same mark and idea as the reference: do not invent a new logo. Clean up the shapes so they are crisp, centred and perfectly symmetrical, with comfortable padding (the mark fills about 60% of the canvas).

Style: flat with very subtle depth. Background is a solid deep navy (#070D16) filling the whole square edge to edge, with a faint radial glow of blue (#2F8CFF) behind the mark. The mark itself is bright blue (#2F8CFF) to sky blue (#8CC4FF).

No text, no letters, no rounded-corner mask, no drop shadow outside the square, no transparency, no border, no mockup of a phone. Just the full-bleed square icon.
```

---

## 2. Feature graphic

**Attach:** `store/feature-graphic-1024x500.png`, `store/icon-512.png`, `store/screenshots/2-voice-follow-recording.png`

```
Design a Google Play feature graphic for a teleprompter app called "Cueo Teleprompter". Landscape, 1536 × 1024. Keep every important element inside the middle horizontal band (the central 1536 × 750 area), because I will crop it to a wide 1024 × 500 banner.

Layout:
- Left half: the app icon from the attached reference (small, top of the text block), then the headline "Cueo Teleprompter" in large bold white sans-serif, and under it one line in sky blue (#8CC4FF): "The script follows your voice."
- Right half: a modern black smartphone, slightly tilted, showing the attached recording screenshot exactly as it is. Do not redraw or change the text on the phone screen.

Background: deep navy (#070D16) with a soft blue (#2F8CFF) glow behind the phone and a few faint horizontal lines suggesting lines of script, the middle one highlighted.

Spell the text exactly as written. No other words, no store badges, no "free", no ratings, no people, no QR codes.
```

---

## 3. Phone screenshots (five images)

Use the same prompt for each one. Change only the attached screenshot and the headline.

**Attach:** one file from `store/screenshots/` at a time

```
Make a Google Play store screenshot, portrait 1024 × 1536.

Take the attached app screenshot and place it, completely unchanged, inside a realistic modern black smartphone frame with thin bezels. The phone is upright, centred, and fills the lower 75% of the image; its bottom edge may run off the canvas. Do not redraw, retype, translate, crop or restyle anything on the phone screen: it must stay pixel-accurate to the attachment.

Above the phone, centred, put this headline in bold white sans-serif on two lines at most:
"<HEADLINE>"
and under it this smaller line in sky blue (#8CC4FF):
"<SUBLINE>"

Background: deep navy (#070D16) with a soft blue (#2F8CFF) glow behind the phone. Flat, clean, lots of space. Spell the text exactly as written. No other words, badges, hands, people or extra devices.
```

| Attach | HEADLINE | SUBLINE |
|---|---|---|
| `2-voice-follow-recording.png` | The script follows your voice | Each word lights up as you say it |
| `4-studio.png` | Read into the lens | The script never appears in your video |
| `3-adjust.png` | Make it yours | Scroll, text and camera in one panel |
| `1-scripts.png` | All your scripts in one place | Write, paste or import Word files |
| `5-editor.png` | Write and edit anywhere | Add notes to yourself in [brackets] |

Upload them to Play in that order: the first two are the ones most people see.

---

## If ChatGPT changes the app screen

It sometimes repaints small text. Add this line and regenerate:

```
You changed the content of the phone screen. Use the attached screenshot as the screen exactly, with no edits; only the frame, background and headline are yours to draw.
```
