#!/bin/sh
# Build the ROMs the tests use into tests/roms/.
set -e
cd "$(dirname "$0")/.."
mkdir -p tests/roms
for build in default POLISHED_YELLOW POLISHED_YELLOW_DX; do
	make tidy >/dev/null
	if [ "$build" = default ]; then flags=; else flags="$build=1"; fi
	make -j"$(nproc)" yellow $flags
	name=$(echo "$build" | tr 'A-Z' 'a-z')
	cp pokeyellow.gbc "tests/roms/$name.gbc"
	cp pokeyellow.sym "tests/roms/$name.sym"
done
make tidy >/dev/null
