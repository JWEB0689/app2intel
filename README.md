# app2intel

Drop in any macOS **Apple Silicon** `.app` (as a `.zip` or `.dmg`) and get back an **Intel (x86_64)** `.app`.

## How it works

Most apps ship as Universal binaries containing both `arm64` and `x86_64` slices.
This repo's script (`app2intel.sh`, also usable directly on your Mac) scans every
Mach-O binary in the bundle and, when each one already contains an Intel slice,
thins the whole bundle down to Intel-only and re-signs it ad-hoc.

There is no ARM64 → x86_64 binary translator (Rosetta 2 only translates
Intel → Apple Silicon, never the reverse), so a genuinely ARM64-only binary
cannot be converted. The script detects that case and names the exact files
that block it instead of producing a broken app.

## Convert via GitHub Actions (nothing to install)

1. **Get your app into the workflow** — pick one:
   - **URL (any size):** paste the vendor's direct download link, or attach your
     `.zip`/`.dmg` to a [release](../../releases) in this repo and copy the asset link.
   - **Repo upload (small apps):** drag the `.zip` into the `uploads/` folder on
     github.com (browser uploads cap at ~25 MB per file).
2. **Actions → "Convert .app to Intel" → Run workflow**, and paste the URL or the
   repo path (e.g. `uploads/MyApp.zip`).
3. When the run finishes, download the converted app from the run's
   **Artifacts**, or from the **release** it creates automatically
   (disable per-run with the `make_release` toggle).

On first launch: right-click the app → **Open**, if Gatekeeper complains.

## Convert locally on your Mac

```bash
./app2intel.sh "/Applications/SomeApp.app"        # needs Xcode command line tools
./app2intel.sh "/Applications/SomeApp.app" "/tmp/SomeApp-Intel.app"
```

## Limits

- ARM64-only binaries can't be converted — the script exits and lists them.
- Ad-hoc re-signing drops notarization; apps with strict signature checks
  (Mac App Store apps, some auto-updaters) may refuse to run after conversion.
