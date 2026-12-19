# Crest: Connect IQ Store listing

Public update 1.1.0 uploaded 2026-12-09 (new layout, What's New and screenshot); the description on the store page is the version of record, so edit that one rather than pasting this file over it.

Public release submitted 2026-12-08 as version 1.0.0 (free, production app id), awaiting Garmin review: https://apps.garmin.com/apps/16953d21-85a0-43fb-a8b0-c9060f5f2cd4

Beta uploaded 2026-12-08 as version 1.0.0: https://apps.garmin.com/apps/046bf90a-f31c-493f-9c91-62cd60be0fa7 (category Digital, contact dosageconnectlabs@gmail.com, "collects user data": No). Upload `dist/beta/Crest-beta.iq` for a beta (or `dist/Crest.iq` for the public release), plus `store/crest/icon.png` as the app icon, `store/crest/cover_500.png` as the cover and the screenshots in `store/crest/screenshots/`. The form rejects the characters < and > in the description, and takes screen images one per slot.

**App name:** Crest

**Category:** Watch Faces

**Short description** (one line):
A big two-tone time in the middle of the dial, four ring gauges round it, and icons that only use colour when it means something.

**Description:**

Crest puts a big, bold time in the middle of the dial, hours in your accent colour and minutes in white, and arranges everything else round it out to the edge of the screen.

- Four ring gauges (by default): steps and floors climbed above the time, Body Battery and stress below, each filling toward its goal or level
- Yesterday, today and tomorrow between the top rings, today in an outlined box
- Heart rate under the time
- The weather with today's low and high at the top, and the watch's battery as a filled cell at the bottom
- To the left of the time, a bell over your notification count, which hides when there are none; AM / PM to the right
- Large, bold numbers throughout, easy to read at a glance
- Clean, professionally drawn icons (Material Symbols) in every size

Colour only when it tells you something: the rings are quiet greys; the steps and floors icons turn green once you reach the day's goal, the Body Battery icon goes from green to amber to coral as it drains, and the stress icon follows Garmin's own bands (blue at rest, then yellow, orange and coral).

Touch and hold any data area to open Garmin's own page for it: heart rate, Body Battery, stress, weather, steps, notifications and more.

**Make it yours** (in the Garmin Connect app, open your watch, then Watch Faces, Crest, Settings):

- 8 accent colours: Sage, Glacier, Ember, Lime, Coral, Gold, Violet, White
- Hours in white, the accent, or light gray; leading zero on or off
- Choose what each of the seven fields shows: heart rate, active or total calories, notifications, steps, distance, floors, intensity minutes, Body Battery, stress, battery, next sunrise/sunset, UV index, weekly run or bike distance, altitude, weather, next calendar event, training status or recovery time
- A colour of its own for every field (for a ring field, the ring's colour)
- Battery shown as % or as days left
- Night mode: only a dim clock during your sleep hours
- Always-on style for AMOLED: time and date, or time only

Always-on mode on AMOLED watches shows a dim, minimal version that moves slightly every minute to protect the screen.

Active calories are estimated on the watch from total calories and your profile, because watch faces don't receive Garmin's own active-calorie figure. They can differ slightly from the number in Garmin Connect.

**Privacy:** Crest reads data only on your watch to display it. It doesn't collect, store or send any data anywhere.

**Permissions it asks for:**

- Sensor history: Body Battery and stress
- User profile: height, weight and age for the active-calorie estimate, and your sleep hours for night mode
- Complications: sunrise and sunset, floors, training status, recovery time, weekly run and bike distance, the next calendar event, and opening Garmin's pages when you touch and hold

**Credits:** Set in Barlow Semi Condensed by Jeremy Tribby (SIL Open Font License 1.1). Icons from Material Symbols by Google (Apache License 2.0).

**What's new (1.1.0):** Bigger, bolder text around the time. Heart rate now sits under the time, and the notification count is inside the bell (which hides when there are none). Today's low and high next to the temperature. Body Battery and stress read live from the watch. Grey clouds in the weather icons.

**What's new (1.0.0):** First release.
