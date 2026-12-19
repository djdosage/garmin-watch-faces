# Massif: Connect IQ Store listing

Public update 1.1.2 uploaded 2026-12-10 (after 1.1.1 earlier that day and 1.1.0 on 2026-12-09) (new layout, What's New and screenshot); the description on the store page is the version of record, so edit that one rather than pasting this file over it.

Public release submitted 2026-12-08 as version 1.0.0 (free, production app id), awaiting Garmin review: https://apps.garmin.com/apps/4712690e-5ab2-4a6a-8ba2-11e90a1e2fbe

Beta uploaded 2026-12-07 as version 1.0.0, updated 2026-12-08 to 1.0.1, then 1.0.2 (Material Symbols icons, sunrise/sunset from the watch, training status and recovery time) (edge to edge, black background, new icons): https://apps.garmin.com/apps/09922a21-d2a2-42db-942a-8ca40fba14db (category Digital, contact dosageconnectlabs@gmail.com, "collects user data": No). The form rejects the characters < and > in the description, and takes screen images one per slot.

Paste these into the store's submission form. Upload `dist/Massif.iq` (or `dist/beta/Massif-beta.iq` for a beta), plus `store/massif/icon.png` as the app icon, `store/massif/cover_500.png` as the cover and the screenshots in `store/massif/screenshots/`.

**App name:** Massif

**Category:** Watch Faces

**Short description** (one line):
A very wide time across the full dial, a week strip, status lights, and seven data fields you can colour one by one.

**Description:**

Massif gives the time the full width of the dial. The whole round screen is one surface cut into zones that run edge to edge, built for AMOLED and memory-in-pixel Garmin watches.

From the top:

- The date in a tab under the rim
- A headline: by default the weather, with today's low and high
- A dark band across the dial holding the week (today lit, the weekend in red, AM/PM in a tag) and the time in very large shaded digits
- A light on each end of the band, following the rim, lit while notifications are waiting
- Two rows of data: a named value and an icon value on each, with icons set in small tinted badges, plus an end value on the first row. By default: steps, Body Battery and stress, then active calories and heart rate
- The watch's battery as a filled cell in a tab above the bottom rim, with a Bluetooth icon while your phone is connected

Touch and hold any data area to open Garmin's own page for it: heart rate, Body Battery, stress, weather, steps, calendar and more.

**Make it yours** (in the Garmin Connect app, open your watch, then Watch Faces, Massif, Settings):

- 8 accent colours: Sage, Glacier, Ember, Lime, Coral, Gold, Violet, White
- Data colours: each data type in its own colour, everything in your accent colour, or monochrome
- A colour of its own for every data field: leave it on Automatic or pick any of the eight
- Choose what each of the six fields shows: heart rate, active or total calories, notifications, steps, distance, floors, intensity minutes, Body Battery, stress, battery, next sunrise/sunset, UV index, weekly run or bike distance, altitude, weather, next calendar event
- Hours in white, accent or light gray; leading zero on or off; values in white, accent, or a light tint of it
- Battery shown as % or as days left
- Night mode: only a dim clock during your sleep hours
- Always-on style for AMOLED: time and date, or time only

Always-on mode on AMOLED watches shows a dim, minimal version that moves slightly every minute to protect the screen. On memory-in-pixel watches the shading is replaced by flat fills, which read better on those screens.

Active calories are estimated on the watch from total calories and your profile, because watch faces don't receive Garmin's own active-calorie figure. They can differ slightly from the number in Garmin Connect.

**Privacy:** Massif reads data only on your watch to display it. It doesn't collect, store or send any data anywhere.

**Permissions it asks for:**

- Sensor history: Body Battery and stress
- User profile: height, weight and age for the active-calorie estimate, and your sleep hours for night mode
- Complications: weekly run and bike distance, the next calendar event, and opening Garmin's pages when you touch and hold

**Credits:** Set in Barlow Semi Condensed by Jeremy Tribby (SIL Open Font License 1.1).

**What's new (1.1.0):** The weather with today's low and high now sits under the date, and the battery moves to the bottom tab as a filled cell. Stress sits next to Body Battery, heart rate below. Larger, bolder labels. Body Battery and stress read live from the watch. Grey clouds in the weather icons.

**What's new (1.0.0):** First release.
