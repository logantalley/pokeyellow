#!/bin/sh
# Build the ROMs the tests use into tests/roms/.
set -e
cd "$(dirname "$0")/.."
mkdir -p tests/roms
build() {
	name=$1; shift
	make tidy >/dev/null
	make -j"$(nproc)" yellow "$@"
	cp pokeyellow.gbc "tests/roms/$name.gbc"
	cp pokeyellow.sym "tests/roms/$name.sym"
}
build default
build polished_yellow POLISHED_YELLOW=1
build polished_yellow_dx POLISHED_YELLOW_DX=1
build kep_dx KEP=1 POLISHED_YELLOW_DX=1
make tidy >/dev/null
