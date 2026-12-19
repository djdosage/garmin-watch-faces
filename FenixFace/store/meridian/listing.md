# Meridian: Connect IQ Store listing

Public update 1.1.0 uploaded 2026-12-09 (new layout, What's New and screenshot); the description on the store page is the version of record, so edit that one rather than pasting this file over it.

Public release submitted 2026-12-08 as version 1.0.0 (free, production app id), awaiting Garmin review: https://apps.garmin.com/apps/34ae1e69-7bf8-4ab4-ae98-36f8286f12eb

Beta uploaded 2026-12-07 as version 1.0.0, updated 2026-12-08 to 1.0.1, then 1.0.2 (Material Symbols icons, sunrise/sunset from the watch, training status and recovery time): https://apps.garmin.com/apps/917a7114-3ab0-41c6-a1ca-fc070c92ad6b (category Analog, contact dosageconnectlabs@gmail.com, "collects user data": No). The form rejects the characters < and > in the description, and takes screen images one per slot.

Paste these into the store's submission form. Upload `dist/Meridian.iq` (or `dist/beta/Meridian-beta.iq` for a beta), plus `store/meridian/icon.png` as the app icon, `store/meridian/cover_500.png` as the cover and the screenshots in `store/meridian/screenshots/`.

**App name:** Meridian

**Category:** Watch Faces

**Short description** (one line):
Hands over three sub-dials, with two gauges built into a finely ticked ring, and every element in a colour you choose.

**Description:**

Meridian is an analog face for people who still want their numbers: hour and minute hands over three sub-dials, inside a finely ticked ring, built for AMOLED and memory-in-pixel Garmin watches.

- Round-tipped hands: a broad hour hand and a minute hand tipped in your accent, with a thin second hand while the watch is awake
- An outer ring with a tick every half minute and a bold baton at each hour
- Two gauges built into the ring: an unbroken run of bars across the top-left quarter and another across the bottom-right, brightening toward the leading end, each with its icon and value (Body Battery and stress by default)
- Two sub-dials with progress rings, either side of the centre (steps and active calories by default)
- A third sub-dial below: the weather with today's low and high by default
- The date at the top with heart rate above it, notifications at the lower left, and the watch's battery as a filled cell at the bottom
- A pure black background, with the ring running right out to the edge of the screen

Touch and hold any data area to open Garmin's own page for it: heart rate, Body Battery, stress, weather, steps, calendar and more.

**Make it yours** (in the Garmin Connect app, open your watch, then Watch Faces, Meridian, Settings):

- 8 accent colours: Sage, Glacier, Ember, Lime, Coral, Gold, Violet, White
- Data colours: each data type in its own colour, everything in your accent colour, or monochrome
- A colour of its own for every data field and both ring gauges: leave it on Automatic or pick any of the eight
- Choose what each of the five fields shows: heart rate, active or total calories, notifications, steps, distance, floors, intensity minutes, Body Battery, stress, battery, next sunrise/sunset, UV index, weekly run or bike distance, altitude, weather, next calendar event. The sub-dial rings fill for anything with a goal or a percentage.
- Give either sub-dial ring its own metric: steps inside, Body Battery or stress around it
- Choose what the two ring gauges track: battery, steps, Body Battery, stress, floors or intensity minutes
- Hands in white, accent or light gray; second hand on or off; values in white, accent, or a light tint of it
- Battery shown as % or as days left
- Night mode: only dim hands during your sleep hours
- Always-on style for AMOLED: hands and date, or hands only

Always-on mode on AMOLED watches shows a dim, minimal version that moves slightly every minute to protect the screen. On memory-in-pixel watches the shading is replaced by flat fills, which read better on those screens.

Active calories are estimated on the watch from total calories and your profile, because watch faces don't receive Garmin's own active-calorie figure. They can differ slightly from the number in Garmin Connect.

**Privacy:** Meridian reads data only on your watch to display it. It doesn't collect, store or send any data anywhere.

**Permissions it asks for:**

- Sensor history: Body Battery and stress
- User profile: height, weight and age for the active-calorie estimate, and your sleep hours for night mode
- Complications: weekly run and bike distance, the next calendar event, and opening Garmin's pages when you touch and hold

**Credits:** Set in Barlow Semi Condensed by Jeremy Tribby (SIL Open Font License 1.1).

**What's new (1.1.0):** A broader hour hand and an accent-tipped minute hand. Each ring gauge shows its value beside its icon, the battery sits at the bottom, and all text is larger and bolder. Body Battery and stress read live from the watch. Grey clouds in the weather icons.

**What's new (1.0.1):** The ring now runs right out to the edge on a pure black background; gauges are unbroken runs of bars with their symbols set inside; either sub-dial ring can follow its own metric; Body Battery has its own figure icon, the heart is red and the active-calorie flame orange.

**What's new (1.0.0):** First release.
