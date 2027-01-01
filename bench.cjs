"use strict";
const {loadEngine} = require("./index.cjs");
const assert = require("node:assert/strict");
const fs = require("node:fs");

// Independent, column-major spawn order as in the reference browser game.
// One Mulberry32 stream per game, two draws per spawn (value, then location).
function random(seed) {
  return () => {
    let a = seed = (seed + 0x6D2B79F5) | 0;
    a = Math.imul(a ^ (a >>> 15), a | 1);
    a ^= a + Math.imul(a ^ (a >>> 7), a | 61);
    return ((a ^ (a >>> 14)) >>> 0) / 4294967296;
  };
}
function spawn(b,rng) {
  const empty=[];
  for (let col=0;col<4;col++) for(let i=col;i<16;i+=4) if(!b[i]) empty.push(i);
  assert.ok(empty.length);
  const r=rng()<.9?1:2;
  b[empty[Math.floor(rng()*empty.length)]]=r;
}
function slide(b,d) {
  const a=Array(16).fill(0);
  let gain=0;
  for (let i=0;i<4;i++) {
    const start=[i,i*4+3,i+12,i*4][d], inc=[4,-1,-4,1][d];
    let k=start, last=0;
    for (let j=start;j!==start+inc*4;j+=inc) {
      if (!b[j]) continue;
      if (last===b[j]) { gain+=2**(++a[k-inc]); last=0; }
      else { last=a[k]=b[j]; k+=inc; }
    }
  }
  return {a,gain,legal:a.some((r,i)=>r!==b[i])};
}
function play(e,seed,policy,show=false) {
  const rng=random(seed);
  let b=Array(16).fill(0), score=0, moves=0, ms=0, fallback=0;
  spawn(b,rng); spawn(b,rng);
  while (true) {
    if(show) {
      console.log("Move",moves,"score",score);
      for(let j=0;j<16;j+=4) console.log(b.slice(j,j+4).map(r=>String(r?2**r:".").padStart(4)).join(""));
    }
    if(!b.includes(0) && [0,1,2,3].every(d=>!slide(b,d).legal)) break;
    const bits=b.reduceRight((u,r)=>(u<<4n)|BigInt(r),0n);
    const t=performance.now();
    const dir=policy==="new"?e.decide(bits):e.choose(bits,policy==="old"?120:0);
    ms+=performance.now()-t;
    assert.ok(dir>=0 && dir<4);
    if(policy==="new" && e.policyMove(bits)<0) fallback++;
    const x=slide(b,dir);
    assert.ok(x.legal);
    score+=x.gain; b=x.a;
    spawn(b,rng);
    assert.ok(++moves<10000);
  }
  return {seed,score,moves,tile:2**Math.max(...b),fallback,ms};
}
function run(e,n,start,policy,show=false) {
  assert.ok(["new","old","td"].includes(policy));
  const games=Array.from({length:n},(_,i)=>play(e,start+i,policy,show));
  const sum=k=>games.reduce((s,g)=>s+g[k],0);
  const xs=games.map(g=>g.score).sort((a,b)=>a-b);
  const mean=sum("score")/n;
  const se=Math.sqrt(xs.reduce((s,x)=>s+(x-mean)**2,0)/(n*(n-1)));
  console.log(JSON.stringify({policy,n,start,mean,se,min:xs[0],median:(xs[(n-1)>>1]+xs[n>>1])/2,
    p90:xs[Math.ceil(.9*n)-1],max:xs[n-1],under100:xs.filter(x=>x<100).length,
    avgMoves:sum("moves")/n, fallback:sum("fallback"), msPerMove:sum("ms")/sum("moves"),
    bestSeed:games.find(g=>g.score===xs[0]).seed}));
  return games;
}
if (require.main===module) {
  const [size="256",offset="35270000",...policies]=process.argv.slice(2);
  const n=Number(size),start=Number(offset);
  assert.ok(Number.isInteger(n) && n>0 && Number.isSafeInteger(start));
  const e=loadEngine();
  if(!policies.length) policies.push("new");
  const results=policies.map(k=>run(e,n,start,k,n===1));
  if (process.env.CSV) {
    const rows=[["seed",...policies.flatMap(k=>[k+"_score",k+"_moves",k+"_tile"])]];
    for (let i=0;i<n;i++) {
      rows.push([start+i,...results.flatMap(g=>[g[i].score,g[i].moves,g[i].tile])]);
    }
    fs.writeFileSync(process.env.CSV,rows.map(row=>row.join(",")+"\n").join(""));
  }
}
module.exports={play,slide,random,spawn};
