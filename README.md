# garmin-watch-faces

Connect IQ watch faces for the fenix 8 Solar (MIP). Each face is a
self-contained Connect IQ project in its own folder.

| Face | Devices | What it is |
|---|---|---|
| [Ridgeline](ridgeline/) | fenix 8 Solar 47mm / 51mm | Stock-fenix-style layout; every data slot is picked on the watch |

<img src="ridgeline/docs/preview.png" width="300" alt="Ridgeline layout mock">

## Building any face

1. Install the Connect IQ SDK and the Monkey C extension for VS Code, and
   download the fenix 8 devices in the SDK Manager.
2. Open the face's folder in VS Code and run **Monkey C: Build for Device**.
3. Copy the `.prg` into `GARMIN/APPS` on the watch. The fenix 8 connects as an
   MTP device: on a Mac use OpenMTP, and quit Garmin Express first.

Each face's README has the details.

## Signing key

Builds are signed with your `developer_key.der`. It is git-ignored on purpose.
Keep a backup outside this repo: if you publish to the store, every update has
to be signed with the same key.
