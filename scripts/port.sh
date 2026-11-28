#!/usr/bin/env bash
# Recompile a GameCube disc for the browser.
# Usage: scripts/port.sh <name> <disc.iso|.gcm|.rvz|.gcz|.ciso>     (cwd = repo root)
# Output: build/web-<name>/{index.html,game.js,game.wasm,game.data}; the disc image stays in
# games/<name>/disc.iso and is served next to the page (read over HTTP ranges, never packed).
set -euo pipefail
name="$1"; src="$2"
root="$(cd "$(dirname "$0")/.." && pwd)"
game="$root/games/$name"
out="$root/build/web-$name"
jobs="${JOBS:-$(nproc)}"
mkdir -p "$game"

# genérico (qualquer main.dol, sem config por jogo): o hub marca o build como experimental
echo "== experimental"

# emsdk pinned by scripts/setup.sh
# shellcheck disable=SC1091
source "$root/emsdk/emsdk_env.sh" >/dev/null

echo "== [1/5] disco"
case "${src,,}" in
  *.iso|*.gcm)
    rm -f "$game/disc.iso"; ln -s "$(readlink -f "$src")" "$game/disc.iso" ;;
  *.rvz|*.gcz|*.ciso|*.wia)
    # compressed Dolphin formats: plain ISO once (the builder keeps it, publish moves it next to the game)
    if [ ! -e "$game/disc.iso" ]; then
      "${DOLPHIN_TOOL:-dolphin-tool}" convert -i "$src" -o "$game/disc.iso.tmp" -f iso
      mv "$game/disc.iso.tmp" "$game/disc.iso"
    fi ;;
  *) echo "unsupported disc format: $src" >&2; exit 2 ;;
esac

echo "== [2/5] executável"
rm -rf "$game/data"
python3 "$root/scripts/gc_sys.py" "$game/disc.iso" "$game/data"
cp "$root/web/config.toml" "$game/data/config.toml"

echo "== [3/5] recompilador"
if [ ! -x "$root/build/native/nWiiRecomp/nwiirecomp" ]; then
  cmake -S "$root" -B "$root/build/native" -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DSDL_PIPEWIRE=OFF -DNWII_BUILD_STUDIO=OFF >/dev/null
  cmake --build "$root/build/native" --target nwiirecomp -j"$jobs"
fi

echo "== [4/5] traduzindo"
rm -rf "$game/export"
cat > "$game/recomp_config.toml" <<EOF
project_name = "game"
input_game_dir = "$game/data"
output_dir = "$game/export"
runtime_source_dir = "$root/nWiiRuntime"
split_output = true
# assinaturas do SDK (Dolphin totaldb.dsy): dão nome a PADRead, GX*, OS*... e ligam o HLE do runtime sem config por jogo
sdk_sigdb = "$root/third_party/dolphin-sigdb/totaldb.dsy"
EOF
"$root/build/native/nWiiRecomp/nwiirecomp" "$game/recomp_config.toml" | grep -v '^\[Recompiler\] Generated'

echo "== [5/5] compilando WASM"
emcmake cmake -S "$root/web" -B "$game/build-web" -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DEXPORT_DIR="$game/export" -DGAME_DATA="$game/data" >/dev/null
cmake --build "$game/build-web" -j"$jobs"

rm -rf "$out"; mkdir -p "$out"
cp "$game/build-web/game.js" "$game/build-web/game.wasm" "$game/build-web/game.data" "$out/"
cp "$root/web/index.html" "$out/index.html"
# objetos do emcc e fontes gerados: grandes e refeitos a cada build
rm -rf "$game/build-web" "$game/export"
echo "== done: $out"
