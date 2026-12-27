#!/usr/bin/env bash
# Fetch the Digirig Zero documentation and software into vendor/digirig-zero/
# (gitignored). The --variant zero build bakes the software package from there.
# The same script, and the same pinned checksum, as aprs-digi-pi-ter.
#
#   tools/fetch_digirig_zero.sh
#
# The vendor publishes the package at one URL and updates it in place, so the
# copy this repository was written and tested against is pinned by checksum.
# A different download is kept beside the pinned one, never over it, and the
# script says so: a changed installer is worth reading before it goes on a card.
#
# Nothing downloaded is executed here. The PDFs are taken from inside the
# package, which is where the vendor's own copies live.
set -euo pipefail

PINNED_SHA256=e1767a47b899e8252020ffe1ee26c146324266678304b3ea786a0881f4291eee   # VERSION e4682a7 2026-12-18
BASE=https://digirig.net
PKG_URL="${BASE}/wp-content/uploads/digirig-zero-software.tar.gz"
SCHEMATIC_URL="${BASE}/wp-content/uploads/digirig-zero-0_2-schematic.pdf"
IMAGES=(2026/11/DRZERO-1.jpg 2026/11/DRZERO-2.jpg 2026/11/DRZERO-3.jpg 2026/12/digirig-zero-blocks.png)
PAGES=("getting-started-with-digirig-zero/ getting-started-with-digirig-zero.html"
       "product/digirig-zero/ product-digirig-zero.html")

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
V="${REPO}/vendor/digirig-zero"
mkdir -p "$V/docs" "$V/images" "$V/web"
get() { curl -fsSL --retry 3 -o "$2.part" "$1" && mv "$2.part" "$2"; }

echo "== software package"
get "$PKG_URL" "$V/download.tar.gz"
sum="$(sha256sum "$V/download.tar.gz" | cut -d' ' -f1)"
ver="$(tar -xzOf "$V/download.tar.gz" digirig-zero-software/VERSION 2>/dev/null || echo unknown)"
if [[ "$sum" == "$PINNED_SHA256" ]]; then
  mv "$V/download.tar.gz" "$V/digirig-zero-software.tar.gz"
  echo "  pinned version ($ver), checksum matches"
else
  mv "$V/download.tar.gz" "$V/digirig-zero-software-${sum:0:12}.tar.gz"
  echo "  WARNING: the vendor's package has changed (VERSION $ver, sha256 $sum)."
  echo "  Kept as $(basename "$V")/digirig-zero-software-${sum:0:12}.tar.gz. The build still uses"
  echo "  digirig-zero-software.tar.gz$([[ -f "$V/digirig-zero-software.tar.gz" ]] || echo ', which is missing'). Read the new"
  echo "  install.sh before pointing PI_ZERO_SOFTWARE at it."
fi
if [[ -f "$V/digirig-zero-software.tar.gz" ]]; then
  rm -rf "$V/software"; mkdir -p "$V/software"
  tar -xzf "$V/digirig-zero-software.tar.gz" -C "$V/software"
  cp "$V"/software/digirig-zero-software/*.pdf "$V/docs/"
  echo "  extracted to vendor/digirig-zero/software; PDFs to docs/"
fi

echo "== schematic, images, pages"
get "$SCHEMATIC_URL" "$V/docs/$(basename "$SCHEMATIC_URL")"
for i in "${IMAGES[@]}"; do get "${BASE}/wp-content/uploads/${i}" "$V/images/$(basename "$i")"; done
for p in "${PAGES[@]}"; do read -r path name <<<"$p"; get "${BASE}/${path}" "$V/web/${name}"; done
find "$V/docs" "$V/images" "$V/web" -type f -printf "  %P\n" | sort
