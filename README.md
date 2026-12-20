# garmin-watch-faces

Connect IQ watch faces and a bike data field.

Everything is in [FenixFace](FenixFace/), built with `FenixFace/tools/build.sh`
(see [its README](FenixFace/README.md)). Previews are simulator captures on the
fēnix 9 Pro 51mm with sample data (`FenixFace/docs/previews/`).

### Faces in use (fēnix 9 Pro 51mm)

<table>
<tr>
<td align="center" width="20%"><img src="FenixFace/docs/previews/crest.png" width="180" alt="Crest"><br><b>Crest</b><br><sub>Big time between four arc gauges, yesterday / today / tomorrow</sub></td>
<td align="center" width="20%"><img src="FenixFace/docs/previews/massif.png" width="180" alt="Massif"><br><b>Massif</b><br><sub>Very wide time under a week strip, two rows of data</sub></td>
<td align="center" width="20%"><img src="FenixFace/docs/previews/ridge.png" width="180" alt="Ridge"><br><b>Ridge</b><br><sub>Six goal rings around the clock and a 7-day history band</sub></td>
<td align="center" width="20%"><img src="FenixFace/docs/previews/titan.png" width="180" alt="Titan"><br><b>Titan</b><br><sub>Silver square time between steel bays, ticked gauges, a rain clock round the weather</sub></td>
<td align="center" width="20%"><img src="FenixFace/docs/previews/ridgeline.png" width="180" alt="Ridgeline"><br><b>Ridgeline</b><br><sub>Stock-fēnix layout, Body Battery and stress graphs</sub></td>
</tr>
</table>

### Earlier faces (no longer developed)

<table>
<tr>
<td align="center" width="20%"><img src="FenixFace/docs/previews/alpine.png" width="180" alt="Alpine"><br><b>Alpine</b><br><sub>Calm digital face with battery and steps arcs</sub></td>
<td align="center" width="20%"><img src="FenixFace/docs/previews/summit.png" width="180" alt="Summit"><br><b>Summit</b><br><sub>Large stacked time with segmented side bars</sub></td>
<td align="center" width="20%"><img src="FenixFace/docs/previews/meridian.png" width="180" alt="Meridian"><br><b>Meridian</b><br><sub>Hands over three sub-dials in a ticked ring</sub></td>
</tr>
</table>

### Bike data field (Edge 850)

<table>
<tr>
<td align="center"><img src="FenixFace/docs/previews/ride.png" width="180" alt="Ride"><br><b>Ride</b><br><sub>Speed, power, heart rate and cadence in zone colours</sub></td>
</tr>
</table>

| Folder | Devices | What it is |
|---|---|---|
| `crest/`, `massif/`, `ridge/`, `titan/` | fēnix 9 Pro 51mm | The faces in use, on the shared engine |
| [`ridgeline/`](FenixFace/ridgeline/) | fēnix 9 Pro 51mm, fenix 8 Solar 47mm / 51mm | Its own layout, on the shared data, icons and colours |
| `alpine/`, `summit/`, `meridian/` | fēnix 8 / 9 | Earlier faces on the shared engine |
| `ride/`, `ride2/` | Edge 850 | The Ride bike data field |

## Building any face

1. Install Java 17 and the Connect IQ SDK, and download the devices in the
   SDK Manager ([FenixFace/README.md](FenixFace/README.md) has the steps).
2. From `FenixFace/`, run `tools/build.sh prg <face> <device>`, for example
   `tools/build.sh prg crest fenix9pro51mm`. `tools/build.sh run ...` opens it
   in the simulator instead.
3. Copy the `.prg` into `GARMIN/Apps` on the watch over MTP
   (`FenixFace/tools/dev/README.md`).

## Signing key

Builds are signed with your `developer_key.der`. It is git-ignored on purpose.
Keep a backup outside this repo: if you publish to the store, every update has
to be signed with the same key.
