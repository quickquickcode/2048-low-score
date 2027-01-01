"""Compile the small C++ inference library and assemble the weight payload."""
import argparse
import base64
import gzip
import os
from pathlib import Path
import struct
import subprocess

root = Path(__file__).resolve().parent

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--site', type=Path, help='Also export scripts for a local Relay2048 installation')
    args = parser.parse_args()
    source = root / 'src/player.cpp'
    out = root / 'build'
    out.mkdir(exist_ok=True)
    td = (root / 'models/td.bin').read_bytes()
    table = (root / 'models/policy.bin').read_bytes()
    if len(td) != 268564 or not table or len(table) % 8:
        raise ValueError('invalid weights')
    count = len(table) // 8
    payload = td + struct.pack('<I', count) + table
    (out / 'weights.bin').write_bytes(payload)
    wasm = out / 'player.wasm'
    subprocess.run([os.environ.get('ZIG','zig'), 'c++', '-target', 'wasm32-freestanding',
                    '-O3', '-g0', '-Wl,--strip-all', '-std=c++17', '-ffp-contract=off', '-nostdlib', '-fno-exceptions',
                    '-fno-rtti', '-Wl,--no-entry', '-Wl,--export-memory', '-Wl,--export-dynamic',
                    '-DPOLICY_SIZE='+str(count), source, '-o', wasm], cwd=out, check=True)
    print(f'{count:,} values, {len(payload):,} bytes, WASM {wasm.stat().st_size:,} bytes')
    if args.site:
        for key,data in [('lowscore_engine',wasm.read_bytes()), ('lowscore',payload)]:
            b64 = base64.b64encode(gzip.compress(data, compresslevel=6, mtime=0))
            (args.site / (key+'.js')).write_bytes(b'document.currentScript.relayData="' + b64 + b'";\n')

if __name__=='__main__':
    main()
