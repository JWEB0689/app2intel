#!/usr/bin/env bash
#
# app2intel.sh -- build an Intel (x86_64) .app from a macOS .app bundle.
#
# WHAT IT DOES
#   Scans every Mach-O binary inside the .app. If all of them already contain
#   an x86_64 slice (i.e. the app is "Universal"), it copies the bundle, thins
#   each binary down to x86_64, drops any arm64-only launch preference, and
#   re-signs the bundle ad-hoc so it runs on Intel Macs.
#
# WHAT IT CANNOT DO
#   Translate arm64-only binaries into x86_64. No such converter exists:
#   Rosetta 2 translates Intel -> Apple Silicon, never the reverse. If any
#   binary in the bundle is arm64-only, the script stops and names the exact
#   files that block the conversion. Your options then are: get an Intel build
#   from the vendor, or rebuild the app from source.
#
# USAGE
#   ./app2intel.sh "/Applications/SomeApp.app" ["/path/to/SomeApp-Intel.app"]
#
# REQUIREMENTS: macOS with Xcode command line tools (lipo, codesign, ditto).
#   Install with:  xcode-select --install
#
# Written for bash 3.2 (the bash that ships with macOS).
#
set -eo pipefail

die() { printf 'app2intel: %s\n' "$*" >&2; exit 1; }

[ $# -ge 1 ] || die "usage: $0 <App.app> [output.app]"

SRC="${1%/}"
[ -d "$SRC" ] || die "not a directory: $SRC"
case "$SRC" in
  *.app) ;;
  *) die "not an .app bundle: $SRC" ;;
esac
[ -d "$SRC/Contents" ] || die "no Contents directory -- not a valid .app bundle"

OUT="${2:-${SRC%.app}-Intel.app}"
OUT="${OUT%/}"
[ -e "$OUT" ] && die "output already exists: $OUT (delete it first)"

for tool in lipo ditto codesign; do
  command -v "$tool" >/dev/null 2>&1 \
    || die "'$tool' not found -- install Xcode command line tools: xcode-select --install"
done

# PlistBuddy lives at a fixed path on macOS; allow override for testing.
PLISTBUDDY="${PLISTBUDDY:-/usr/libexec/PlistBuddy}"

# Remove our own output dir if we fail partway, so we never leave a half-built app.
CONVERT_OK=0
cleanup() { [ "$CONVERT_OK" = "1" ] || rm -rf "$OUT"; }
trap cleanup EXIT

echo "Scanning Mach-O binaries in $(basename "$SRC") ..."

thinnable=()
blockers=()
n_thin=0; n_block=0; n_intel=0; n_total=0

# Portable binary pre-filter: dylibs by name, everything else must be executable.
# ([ -x ] is a POSIX shell builtin; find -perm bit semantics differ between
# GNU and BSD find, so we don't rely on them.)
while IFS= read -r -d '' f; do
  case "$f" in
    *.dylib|*.so) ;;
    *) [ -x "$f" ] || continue ;;
  esac
  info="$(lipo -info "$f" 2>/dev/null)" || continue   # not a Mach-O binary
  n_total=$((n_total + 1))
  rel="${f#"$SRC"/}"
  if [[ "$info" == *x86_64* ]]; then
    if [[ "$info" == *arm64* ]]; then
      thinnable+=("$f"); n_thin=$((n_thin + 1))
    else
      n_intel=$((n_intel + 1))
    fi
  else
    blockers+=("$rel"); n_block=$((n_block + 1))
  fi
done < <(find "$SRC" -type f -print0)

[ "$n_total" -gt 0 ] || die "no Mach-O binaries found in $SRC"

if [ "$n_block" -gt 0 ]; then
  printf '\nCannot convert: %d of %d binaries are Apple Silicon-only (no x86_64 slice):\n' \
    "$n_block" "$n_total"
  printf '  - %s\n' "${blockers[@]}"
  cat <<'EOF'

Why: there is no ARM64 -> x86_64 binary converter on macOS. Rosetta 2 only
translates Intel apps to run on Apple Silicon, never the reverse.
Your realistic options:
  1. Check the vendor's website / release page for an Intel build of this app.
  2. Rebuild from source on your Intel Mac (its compilers target x86_64 natively).
EOF
  exit 2
fi

if [ "$n_thin" -eq 0 ]; then
  echo "This app is already Intel-only -- nothing to convert."
  CONVERT_OK=1
  exit 0
fi

printf 'All %d binaries have an x86_64 slice (%d universal, %d already Intel-only).\n' \
  "$n_total" "$n_thin" "$n_intel"
echo "Building Intel-only bundle: $OUT"
ditto "$SRC" "$OUT"

for f in "${thinnable[@]}"; do
  rel="${f#"$SRC"/}"
  lipo "$OUT/$rel" -thin x86_64 -output "$OUT/$rel"
done
echo "Thinned $n_thin universal binaries to x86_64."

# An arm64-only architecture preference would stop the Intel slice from launching.
PLIST="$OUT/Contents/Info.plist"
if "$PLISTBUDDY" -c "Print :LSArchitecturePriority" "$PLIST" >/dev/null 2>&1; then
  "$PLISTBUDDY" -c "Delete :LSArchitecturePriority" "$PLIST" >/dev/null 2>&1 || true
  echo "Removed LSArchitecturePriority from Info.plist."
fi

# Thinning invalidates the original signature -- re-sign ad-hoc.
if codesign --force --deep --sign - "$OUT" >/dev/null 2>&1; then
  echo "Re-signed ad-hoc."
else
  echo "warning: codesign failed -- the app may refuse to launch until re-signed manually."
fi

CONVERT_OK=1

cat <<EOF

Done: $OUT
First launch: if Gatekeeper complains, right-click the app > Open.
Note: ad-hoc signing replaces the developer signature (notarization is lost);
apps with strict signature checks (Mac App Store apps, some auto-updaters) may
refuse to run after conversion.
EOF
