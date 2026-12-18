#!/bin/sh
set -e  # Exit on error

# INITIAL TESTING:
# Copying the files as-is does not work.

IN_RECORD="$1"
IN_USER_DIR="$(dirname "$(dirname "${IN_RECORD}")")"
IN_ASSETS_DIR="$(dirname "${IN_USER_DIR}")/Assets"
OUT_FNAME="$2"
OUT_DIR="${OUT_FNAME}.tmpdir"

# Clean up temp dir
if [ -d "${OUT_DIR}" ]; then
  rm -r "${OUT_DIR}"
fi

# TESTING SPACE
#jq '.' "${IN_RECORD}"; false
#jq '. | .assetUri = (.assetUri | sub("^resdb"; "packdb") | sub ("\\..*son$"; "")) | .id = "R-Main"' "${IN_RECORD}"; false

# Build temp dir
mkdir -p "${OUT_DIR}"

# Copy assets
mkdir -p "${OUT_DIR}/Assets"
for HASH in $(jq -r '.assetManifest | map(.hash) | join("\n")' "${IN_RECORD}"); do
  cp "${IN_ASSETS_DIR}/${HASH}" "${OUT_DIR}/Assets/${HASH}"
done

# Copy record, filtered
jq -c '. | .assetUri = (.assetUri | sub("^resdb"; "packdb") | sub ("\\..*son$"; "")) | .id = "R-Main"' "${IN_RECORD}" >"${OUT_DIR}/R-Main.record"

# Zip it up
(cd "${OUT_DIR}" && (
  rm "${OUT_FNAME}" || true
  zip -D "$(realpath -s "${OUT_FNAME}")" -r Assets/ R-Main.record
))
