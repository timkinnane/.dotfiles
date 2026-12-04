# KINDLE SCRIBE NOTEBOOKS
# Fetch notebooks from a connected Kindle Scribe and convert them to EPUB using
# Calibre's CLI and the KFX Input plugin.
# https://manual.calibre-ebook.com/generated/en/cli-index.html
# https://www.mobileread.com/forums/showthread.php?t=291290
#
# Requires Calibre.app with the KFX Input plugin installed, and Calibre's GUI
# closed (it holds the device exclusively while open).

# USB product name of the device, as macOS reports it (system_profiler SPUSBDataType)
export KINDLE_NAME="${KINDLE_NAME:-Kindle Scribe}"
# Where notebooks are stored locally
export KINDLE_STORE="${KINDLE_STORE:-$HOME/Notebooks/KFX}"
# Where PDFs of the converted notebooks go
export KINDLE_PDF_STORE="${KINDLE_PDF_STORE:-$HOME/Notebooks/PDF}"
# Where notebooks live on the device (path within its storage)
export KINDLE_NOTEBOOKS_PATH="${KINDLE_NOTEBOOKS_PATH:-/.notebooks}"
# Folder holding Calibre's CLI binaries (not on PATH for the macOS app)
export CALIBRE_BIN="${CALIBRE_BIN:-/Applications/calibre.app/Contents/MacOS}"

# Local layout, one folder per notebook (rename or remove at will):
#   $KINDLE_STORE/<uuid>/<uuid>       original notebook files from the device
#   $KINDLE_STORE/<uuid>/<uuid>.epub  converted notebook
#   $KINDLE_PDF_STORE/<date>-<uuid>.pdf  PDF of every epub in $KINDLE_STORE
# A notebook is skipped when a local folder named <uuid> already exists. An epub
# is skipped when its notebook folder has a .pdf-converted marker (so PDFs can
# be renamed or removed without being recreated), or a PDF ending in its name.
# <date> is YYYY-MM-DD from the notebook's modified time on the Kindle, which
# fetching preserves on the local copy. MTP doesn't expose a creation time.
get-notebooks() (
  set -eu
  set -o pipefail

  _debug="$CALIBRE_BIN/calibre-debug"
  _convert="$CALIBRE_BIN/ebook-convert"
  _uuid_re='^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'

  [ -x "$_debug" ] && [ -x "$_convert" ] || { echo "Calibre CLI not found in $CALIBRE_BIN" >&2; exit 1; }
  "$_debug" -r "KFX Input" -- --help >/dev/null 2>&1 \
    || { echo "KFX Input plugin is not installed in Calibre" >&2; exit 1; }
  ioreg -p IOUSB -w0 -l | grep -qF "\"USB Product Name\" = \"$KINDLE_NAME\"" \
    || { echo "$KINDLE_NAME is not connected" >&2; exit 1; }
  ! pgrep -x calibre >/dev/null \
    || { echo "Quit Calibre first, it holds the device exclusively" >&2; exit 1; }

  _tmp="$(mktemp -d)"
  trap 'rm -rf "$_tmp"' EXIT
  mkdir -p "$KINDLE_STORE" "$KINDLE_PDF_STORE"

  # Runs a command, keeping its stderr out of the way unless it fails. Uses >|
  # as the file is reused and noclobber may be set, and reads no stdin so it
  # can't eat the loops' input.
  _run() {
    "$@" 2>|"$_tmp/stderr" </dev/null || { cat "$_tmp/stderr" >&2; return 1; }
  }

  # Calibre's `ebook-device cp` can't copy from MTP devices by plain path (it
  # needs internal object ids), so use the device API through calibre-debug.
  # Prints "NOTEBOOK <id>" per notebook for `list`, and "OK <id>" or
  # "FAIL <id> <error>" per notebook for `fetch`. Calibre logs other things to
  # stdout, so callers pick out those lines.
  cat >| "$_tmp/device.py" <<'PY'
import os
import sys

from calibre.customize.ui import device_plugins
from calibre.devices.scanner import DeviceScanner
from calibre.utils.config import device_prefs


def open_device():
    scanner = DeviceScanner()
    scanner.scan()
    connected = []
    for d in device_plugins():
        try:
            d.startup()
        except Exception:
            continue
        if d.MANAGES_DEVICE_PRESENCE:
            found = d.detect_managed_devices(scanner.devices)
            if found is not None:
                connected.append((found, d))
                break
            continue
        ok, detected = scanner.is_device_connected(d)
        if ok:
            d.reset(detected_device=detected)
            connected.append((detected, d))
    for detected, d in connected:
        try:
            d.open(detected, None)
        except Exception:
            continue
        d.specialize_global_preferences(device_prefs)
        return d


def copy(dev, node, dest):
    os.makedirs(dest, exist_ok=True)
    for f in node.files:
        path = os.path.join(dest, f.name)
        with open(path, 'wb') as out:
            dev.get_file(f.mtp_id_path, out)
        # Keep the device's modified time, as MTP has no creation time
        ts = f.last_modified.timestamp()
        os.utime(path, (ts, ts))
    for d in node.folders:
        copy(dev, d, os.path.join(dest, d.name))


command, root = sys.argv[1], sys.argv[2]
dev = open_device()
if dev is None:
    sys.exit('Unable to open a connected e-book reader')
try:
    storage = next(s for s in dev.filesystem_cache.entries if s.storage_id == dev._main_id)
    base = storage.find_path([p for p in root.split('/') if p])
    if base is None:
        sys.exit('Not found on device: ' + root)
    if command == 'list':
        for d in base.folders:
            print('NOTEBOOK ' + d.name)
    else:
        stage = sys.argv[3]
        for nid in sys.argv[4:]:
            try:
                node = next(d for d in base.folders if d.name == nid)
                copy(dev, node, os.path.join(stage, nid, nid))
                print('OK ' + nid)
            except Exception as e:
                print('FAIL %s %s' % (nid, e))
finally:
    for d in device_plugins():
        try:
            d.shutdown()
        except Exception:
            pass
PY

  echo "Listing notebooks on $KINDLE_NAME..."
  _ids="$(_run "$_debug" -e "$_tmp/device.py" -- list "$KINDLE_NOTEBOOKS_PATH" \
    | sed -n 's/^NOTEBOOK //p' | grep -E "$_uuid_re" || true)"

  # Notebooks still to fetch accumulate in the positional parameters, as
  # splitting a string into arguments differs between bash and zsh
  set --
  _skipped=0
  while IFS= read -r _id; do
    [ -n "$_id" ] || continue
    if [ -n "$(find "$KINDLE_STORE" -maxdepth 2 -type d -name "$_id" -print -quit)" ]; then
      _skipped=$((_skipped + 1))
    else
      set -- "$@" "$_id"
    fi
  done <<EOF
$_ids
EOF

  # Fetch into staging first, so an interrupted fetch never counts as done
  _fetched=0 _failed=0
  _results=""
  if [ "$#" -gt 0 ]; then
    echo "Fetching $# notebooks..."
    _results="$(_run "$_debug" -e "$_tmp/device.py" -- fetch "$KINDLE_NOTEBOOKS_PATH" "$_tmp" "$@" \
      | grep -E '^(OK|FAIL) ' || true)"
  fi

  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    _id="$(echo "$_line" | cut -d' ' -f2)"
    if [ "${_line%% *}" != OK ]; then
      echo "$_id: fetch failed: ${_line#* * }" >&2; _failed=$((_failed + 1)); continue
    fi

    echo "$_id: converting"
    _stage="$_tmp/$_id"
    _run "$_debug" -r "KFX Input" -- "$_stage/$_id" "$_stage/$_id.epub" >/dev/null || true
    # The plugin logs errors without a failing exit code, so check for output
    if [ ! -s "$_stage/$_id.epub" ]; then
      echo "$_id: conversion failed" >&2; _failed=$((_failed + 1)); continue
    fi

    mv "$_stage" "$KINDLE_STORE/$_id"
    _fetched=$((_fetched + 1))
  done <<EOF
$_results
EOF

  echo "Notebooks: $_fetched converted, $_skipped skipped, $_failed failed ($KINDLE_STORE)"

  # Convert every epub to PDF, including ones from earlier runs
  find "$KINDLE_STORE" -maxdepth 2 -type f -name '*.epub' | sort >| "$_tmp/epubs"
  _pdfs=0 _pdf_skipped=0 _pdf_failed=0
  while IFS= read -r _epub; do
    _name="$(basename "$_epub" .epub)"
    _marker="$(dirname "$_epub")/.pdf-converted"
    if [ -e "$_marker" ] \
      || [ -n "$(find "$KINDLE_PDF_STORE" -maxdepth 1 -type f -name "*$_name.pdf" -print -quit)" ]; then
      _pdf_skipped=$((_pdf_skipped + 1))
      continue
    fi

    # Date from the original KFX, falling back to the epub if it was removed
    _kfx="$(find "$(dirname "$_epub")/$_name" -type f -name '*.kfx' -print -quit 2>/dev/null || true)"
    _pdf="$(stat -f %Sm -t %Y-%m-%d "${_kfx:-$_epub}")-$_name.pdf"

    echo "$_pdf: converting to PDF"
    _run "$_convert" "$_epub" "$_tmp/$_pdf" >/dev/null || true
    if [ ! -s "$_tmp/$_pdf" ]; then
      echo "$_pdf: PDF conversion failed" >&2; _pdf_failed=$((_pdf_failed + 1)); continue
    fi

    mv "$_tmp/$_pdf" "$KINDLE_PDF_STORE/$_pdf"
    : >| "$_marker"
    _pdfs=$((_pdfs + 1))
  done < "$_tmp/epubs"

  echo "PDFs: $_pdfs converted, $_pdf_skipped skipped, $_pdf_failed failed ($KINDLE_PDF_STORE)"
  [ "$((_failed + _pdf_failed))" -eq 0 ]
)
