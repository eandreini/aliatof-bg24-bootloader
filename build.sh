#!/bin/bash
set -euo pipefail

project=$(cd "$(dirname "$0")" && pwd)
output=${1:?Usage: bash build.sh output-directory}
mkdir -p "$output"
output=$(cd "$output" && pwd)
sdk=${SILABS_SDK_PATH:-"$HOME/SimplicityStudio/SDKs/2025_6_3"}
studio=${SILABS_STUDIO_ROOT:-"/Applications/Simplicity Studio.app/Contents/Eclipse/developer"}
slc=${SLC_CLI:-"$HOME/.silabs/slt/installs/archive/slc-cli-v6.0.23/slc_cli/slc"}
gcc=${SILABS_GCC_ROOT:-"$studio/toolchains/gnu_arm/12.2.rel1_2023.7"}
commander=${SILABS_COMMANDER:-"$studio/adapter_packs/commander/Commander.app/Contents/MacOS/commander"}
key=${BG24_SIGNING_KEY:?Set BG24_SIGNING_KEY to an existing P-256 private key}
openssl=${OPENSSL_BIN:-openssl}

"$slc" --ignore-slt generate -p "$project/bg24-storage.slcp" -s "$sdk" -d "$output" -np -nocp -o makefile --replace-config

# Pin the prototype key in the bootloader, leaving SE and manufacturing tokens alone.
"$openssl" ec -in "$key" -pubout -conv_form uncompressed -outform DER -out "$output/bg24-public.der"
python3 - "$output" <<'PY'
from pathlib import Path
import sys
out = Path(sys.argv[1])
point = (out / 'bg24-public.der').read_bytes()[-65:]
if len(point) != 65 or point[0] != 4:
    raise SystemExit('Expected an uncompressed ECDSA P-256 public key')
def coordinates(data):
    return ', '.join(f'0x{value:02x}' for value in data)

(out / 'prototype_key.c').write_text(
    '#include <stdint.h>\n'
    f'static const uint8_t x[32] = {{ {coordinates(point[1:33])} }};\n'
    f'static const uint8_t y[32] = {{ {coordinates(point[33:])} }};\n'
    'const uint8_t *__wrap_btl_getSignedBootloaderKeyXPtr(void) { return x; }\n'
    'const uint8_t *__wrap_btl_getSignedBootloaderKeyYPtr(void) { return y; }\n'
)
makefile = out / 'bg24-storage.Makefile'
text = makefile.read_text()
include = '-include bg24-storage.project.mak'
if text.count(include) != 1:
    raise SystemExit('Unexpected SLC Makefile')
flags = '''
C_SOURCE_FILES += prototype_key.c
LD_FLAGS += -Wl,--wrap=btl_getSignedBootloaderKeyXPtr,--wrap=btl_getSignedBootloaderKeyYPtr
'''
text = text.replace(include + flags, include).replace(include, include + flags)
makefile.write_text(text)
PY
make -C "$output" -f bg24-storage.Makefile -j4 "ARM_GCC_DIR=$gcc" release
"$commander" convert "$output/build/release/bg24-storage.out" -o "$output/bg24-storage.s37"
"$commander" convert "$output/bg24-storage.s37" --crc -o "$output/bg24-storage-crc.s37"
