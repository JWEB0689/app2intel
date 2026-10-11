# app2intel

Tools to convert macOS **Apple Silicon / Universal** `.app` bundles into native **Intel (x86_64 / amd64)** `.app` bundles. Available as a native **macOS SwiftUI GUI app**, a **local CLI script**, and an automated **GitHub Actions workflow**.

---

## Solutions Included

### 1. Native macOS GUI App (`app2intel-converter`)
A standalone native macOS SwiftUI app (macOS 13+) built specifically for Intel Macs (`x86_64`).

- **Drag-and-Drop Ingestion:** Accepts `.app` bundles, `.zip` archives, and `.dmg` disk images.
- **Pre-Conversion Architecture Inspection:** Analyzes every Mach-O binary in the bundle and categorizes slices into Universal (`arm64` + `x86_64`), Intel-only (`x86_64`), and blocker files (`arm64`-only).
- **One-Click Thinning & Cleansing:** Thins binaries with `lipo -thin x86_64`, cleans `LSArchitecturePriority` from `Info.plist`, strips quarantine flags, and applies ad-hoc code signatures.
- **Finder Integration:** Directly reveals converted `.app` bundles in Finder.

#### Building and Running the App
```bash
cd app2intel-converter
./build-app.sh
open app2intel-converter.app
```

To run the automated test suite (26 unit & property tests):
```bash
cd app2intel-converter
swift run app2intel-tests
```

---

### 2. Local Terminal Script (`app2intel.sh`)
Thin apps directly from the terminal using standard macOS Command Line Tools:

```bash
# Convert in-place or to a destination
./app2intel.sh "/Applications/SomeApp.app"
./app2intel.sh "/Applications/SomeApp.app" "/tmp/SomeApp-Intel.app"

# Optional: package as a compressed DMG
hdiutil create -volname "SomeApp-Intel" -srcfolder "/tmp/SomeApp-Intel.app" \
  -ov -format UDZO -fs APFS "/tmp/SomeApp-Intel.dmg"
```

---

### 3. GitHub Actions Cloud Workflow (`.github/workflows/convert.yml`)
Convert packages in GitHub Actions without installing anything locally:

1. **Supply your package:**
   - Paste a direct HTTPS download URL, or
   - Upload small packages to the `uploads/` directory in this repository.
2. Go to **Actions → "Convert .app to Intel" → Run workflow**.
3. Choose format (`zip` or `dmg`) and toggle release creation.
4. Download the verified Intel artifact from the run or release assets.

The workflow executes on GitHub's native Intel runner (`macos-13`), performs end-to-end thinning, verifies the Mach-O slices and ad-hoc signatures, and packages the result.

---

### 4. Building from Source for Intel (Tauri / Rust / Native Apps)
For open-source and native applications (such as Tauri or Rust desktop apps), you can also build native Intel (`x86_64`) packages directly in CI:

```yaml
- name: Build macOS Intel (x64)
  runs-on: macos-13
  steps:
    - uses: actions/checkout@v4
    - uses: dtolnay/rust-toolchain@stable
      with:
        targets: x86_64-apple-darwin
    - name: Build binary
      run: cargo build --release --target x86_64-apple-darwin
```

---

## Technical Details & Limits

- **Rosetta 2 Directionality:** Rosetta 2 on macOS translates Intel (`x86_64`) code to Apple Silicon (`arm64`), never the reverse. Pure `arm64`-only binaries (with no `x86_64` slice) cannot be statically translated by macOS tools. In those cases, the app identifies the exact blocker binaries.
- **Code Signing:** Ad-hoc signing (`codesign --force --deep --sign -`) replaces original developer signatures, meaning notarization is dropped. On first launch on macOS, right-click the converted app and choose **Open** if prompted by Gatekeeper.
