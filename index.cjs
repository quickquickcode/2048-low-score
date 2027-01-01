// Offline move selection for standard low-score 2048. No network or RNG.
"use strict";
const {readFileSync} = require("node:fs");
const path = require("node:path");

function loadEngine() {
  const read = file => readFileSync(path.join(__dirname, "models", file));
  const e = new WebAssembly.Instance(new WebAssembly.Module(read("player.wasm"))).exports;
  const table = read("policy.bin"), td = read("td.bin");
  if (td.length !== 268564 || table.length % 8 || table.length+td.length+4 !== e.weightBytes())
    throw Error("Weights and WASM do not match");
  const w = Buffer.from(e.memory.buffer, e.weightPtr(), e.weightBytes());
  w.set(td);
  w.writeUInt32LE(table.length/8,td.length);
  w.set(table,td.length+4);
  e.initZ();
  return e;
}

function createPlayer() {
  const e = loadEngine();
  return cells => {
    if (cells.length !== 16) throw Error("Expected a row-major array of 16 tile values");
    let bits=0n, mass=0;
    for(let i=15; i>=0; --i) {
      const n=cells[i];
      if (n!==0 && (!Number.isInteger(n) || n<2 || n>32768 || (n&(n-1))))
        throw Error("Expected 0 for an empty cell or a power of two between 2 and 32768");
      bits=(bits<<4n)|BigInt(n ? Math.log2(n) : 0);
      mass+=n;
    }
    if (mass+24>=65536) throw Error("Board exceeds the low-score search range");
    return e.decide(bits); // up, right, down, left = 0, 1, 2, 3. No move = -1.
  };
}
module.exports = {createPlayer,loadEngine};
