#!/bin/sh
# Copy the addon (and the probe with --probe) into the local WoW Forever AddOns folder (WSL path).
set -eu
cd "$(dirname "$0")/.."
addons="${WOW_ADDONS:-/mnt/e/World of Warcraft/_forever_/Interface/AddOns}"
mkdir -p "$addons/BindMark"
cp BindMark.toc Bind.lua Marks.lua BindMark.lua Options.lua "$addons/BindMark/"
echo "installed to $addons/BindMark"
if [ "${1:-}" = "--probe" ]; then
    mkdir -p "$addons/BMProbe"
    cp probe/BMProbe/BMProbe.toc probe/BMProbe/BMProbe.lua "$addons/BMProbe/"
    echo "installed to $addons/BMProbe"
fi
