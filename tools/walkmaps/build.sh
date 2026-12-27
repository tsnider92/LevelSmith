#!/bin/bash
# Makes WalkMaps.lua from the game's own files (terrain, buildings, props), which wago.tools serves. usage: build.sh WORKDIR
# The files (about 2.5 GB, 16,000 of them) stay in WORKDIR; a first run takes over half an hour, because the site is asked gently.
# data/: the tiles of both continents (x, y and the ids of their files), road textures, where walking starts (flight masters),
# lifts and portals, and terrain hidden below a city's floor.
set -e
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"/{f,mesh,out}; cd "$1"; cp "$here"/data/* .
for p in vox flat pack; do g++ -O2 -std=c++17 -pthread -Wno-multichar -Wno-unused-result "$here/$p.cpp" -o $p; done
cat ek.tiles kal.tiles | cut -d' ' -f3- | tr ' ' '\n' > list1
python3 -I "$here/download.py" 0.12 list1
python3 -I "$here/objects.py"; python3 -I "$here/download.py" 0.12 list2
python3 -I "$here/mesh.py" list; python3 -I "$here/download.py" 0.12 list3
python3 -I "$here/mesh.py" make
python3 "$here/places.py"
for c in ek kal; do ./vox $c; ./flat $c; ./pack $c; done      # columns of 2 yards, then cells of 8.33, then blocks and regions
python3 "$here/pack.py" "$here/../../WalkMaps.lua" ek kal
