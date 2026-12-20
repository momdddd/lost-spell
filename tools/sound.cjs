// Original mono samples for the trail, no external assets or libraries.
// Rebuild from the repository root with node tools/sound.cjs.
const fs = require('node:fs');
const hz = 24000;
const tau = 2 * Math.PI;
let seed = 387351;
function noise() {
  seed = (Math.imul(1664525, seed) + 1013904223) >>> 0;
  return seed / 2147483648 - 1;
}
const sine=(t,f)=>Math.sin(tau*t*f);
const decay=(t,rate)=>Math.exp(-t*rate);
function wav(name,seconds,fn,fade=0.01) {
  const n = Math.round(seconds*hz);
  const b = Buffer.alloc(44+2*n);
  b.write('RIFF'); b.writeUInt32LE(b.length-8,4); b.write('WAVEfmt ',8);
  b.writeUInt32LE(16,16); b.writeUInt16LE(1,20); b.writeUInt16LE(1,22);
  b.writeUInt32LE(hz,24); b.writeUInt32LE(hz*2,28); b.writeUInt16LE(2,32);
  b.writeUInt16LE(16,34); b.write('data',36); b.writeUInt32LE(2*n,40);
  for(let i=0; i<n; i++) {
    const window = Math.min(1,i/(hz*fade),(n-i)/(hz*fade));
    const v = Math.tanh(fn(i/hz))*window;
    b.writeInt16LE(Math.round(v*30000),44+2*i);
  }
  fs.writeFileSync('game/sound/'+name+'.wav',b);
}
function breeze() {
  let fast=0,slow=0,rumble=0;
  return (t)=>{
    const s=noise();
    fast+=0.21*(s-fast); slow+=0.042*(s-slow); rumble+=0.009*(s-rumble);
    const gust=0.62+0.21*sine(t,0.3)+0.13*sine(t,0.82)+0.07*sine(t,0.13);
    return (slow-rumble)*1.6*gust + (fast-slow)*0.16*gust*gust +
      (sine(t,65.41)+0.62*sine(t,98.1)+0.46*sine(t,131.37))*0.065*(1-gust) +
      sine(t,385+0.7*sine(t,0.35))*0.012*Math.max(0,sine(t,0.16))**4;
  };
}
wav('wind',14,breeze(),0.33);
let coal=0,pop=0;
wav('fire',5.5,t=>{
  coal+=0.08*(noise()-coal);
  if(noise()>0.9993) pop=0.32+noise()*0.19;
  pop*=0.992;
  return coal*0.78 + pop*(noise()+sine(t,590)) + 0.05*noise();
},0.08);
for(let i=0; i<3; i++) {
  let deep=0, high=0;
  wav('step'+i,0.41,t=>{
    deep+=0.083*(noise()-deep); high+=0.49*(noise()-high);
    const heel=0.76*decay(t,23)+0.42*decay(Math.abs(t-0.071-i*0.009),42);
    return deep*heel*2.3+sine(t,96-84*t)*0.4*decay(t,30)+high*heel*0.39;
  },0.005);
}
function chime(t,f) {
  return 0.43*sine(t,f)*decay(t,1.02) + 0.24*sine(t,f*2.001)*decay(t,1.55)
       + 0.19*sine(t,f*3.011)*decay(t,3.35) + 0.16*sine(t,f*4.21)*decay(t,4.16)
       + 0.12*sine(t,f*0.497)*decay(t,1.3);
}
wav('bell',5.4,t=>chime(t,261.63)+0.32*chime(t,263.28)+0.08*noise()*decay(t,48),0.004);
wav('spark',0.72,t=>chime(t*5.5,123.5)*0.61,0.004);
wav('return',3.6,t=>[293.66,440,587.33,739.99].reduce((v,f,i)=>t>i*0.181?v+chime(t-i*0.181,f)*0.53:v,0),0.02);
let crack=0;
wav('branch',1.45,t=>{
  crack+=0.22*(noise()-crack);
  return [0,0.09,0.19,0.44].reduce((v,x,i)=>t>x?v+(crack+0.21*sine(t,157-i*14))*decay(t-x,15+8*i):v,0)+0.12*sine(t,73-t*17)*decay(t,2.4);
},0.004);
