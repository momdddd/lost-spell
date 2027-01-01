// Original trail samples. Stereo canopy, mono positional sounds, deterministic seed.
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
const rise=(t,seconds)=>Math.sin(Math.min(Math.max(t/seconds,0),1)*Math.PI/2)**2;
function band(lo,hi) {
  const a=1-decay(1/hz,tau*hi), b=1-decay(1/hz,tau*lo);
  let first=0, second=0, bass=0;
  return sample=>{
    first+=a*(sample-first);
    second+=a*(first-second);
    bass+=b*(second-bass);
    return second-bass;
  };
}
function wav(name,seconds,fn,{crossfade=0,channels=1}={}) {
  const n = Math.round(seconds*hz), overlap=Math.round(crossfade*hz);
  const samples=Array.from({length:channels},()=>new Float32Array(n+overlap));
  for(let i=0;i<n+overlap;i++) {
    const sample=fn(i/hz);
    if(channels===1) samples[0][i]=sample;
    else for(let c=0;c<channels;c++) samples[c][i]=sample[c];
  }
  const b = Buffer.alloc(44+2*n*channels);
  b.write('RIFF'); b.writeUInt32LE(b.length-8,4); b.write('WAVEfmt ',8);
  b.writeUInt32LE(16,16); b.writeUInt16LE(1,20); b.writeUInt16LE(channels,22);
  b.writeUInt32LE(hz,24); b.writeUInt32LE(hz*2*channels,28); b.writeUInt16LE(2*channels,32);
  b.writeUInt16LE(16,34); b.write('data',36); b.writeUInt32LE(2*n*channels,40);
  for(let i=0;i<n;i++) {
    for(let c=0;c<channels;c++) {
      let v=samples[c][i];
      if(i<overlap) {
        // Equal-power splice. At loop wrap, n-1 continues directly into n.
        const phi=(Math.PI/2)*i/overlap;
        v=v*Math.sin(phi)+samples[c][n+i]*Math.cos(phi);
      } else if(!overlap) v*=rise(i/hz,0.004)*rise((n-i)/hz,0.036);
      b.writeInt16LE(Math.round(Math.tanh(v)*30000),44+2*(i*channels+c));
    }
  }
  fs.writeFileSync('game/sound/'+name+'.wav',b);
}

// Leaves of a deep forest. Nearly nothing below 300 Hz: a low steady rumble
// sounds like a distant train. Gusts come unevenly and the crowns answer in turn.
// Every swell fits the 24 second loop a whole number of times.
const loop=(t,turns,shift=0)=>Math.sin(tau*(turns*t/24+shift));
const crowns=[0,1].map(()=>({body:band(420,1500),thin:band(700,1500),leaf:band(1500,5200),cut:band(1100,5200),shake:band(1.5,9)}));
wav('wind',24,t=>crowns.map((c,i)=>{
  const gust=Math.max(0,.42+.3*loop(t,2,.11+.13*i)+.2*loop(t,5,.37-.1*i)+.14*loop(t,7,.71+.2*i));
  const flutter=Math.max(.25,1+26*c.shake(noise()));
  return c.thin(c.body(noise()))*(.3+1.5*gust)+c.cut(c.leaf(noise()))*(.05+1.15*gust*gust)*flutter;
}),{crossfade:2,channels:2});

// A small camp fire. Dry crackle in front, a soft breath of flame behind it,
// no low roar and no steady beat.
const flame=band(380,1500), lick=band(500,1500), ember=band(900,4600), sway=band(.3,2.5);
let next=0,age=0,pop=0,bite=60,burst=0;
wav('fire',13,t=>{
  if(t>=next) {
    // Crackles come in handfuls, then the fire thinks for a while.
    burst=burst>0?burst-1:Math.floor(2.5+2.5*noise());
    next=t+(burst>0?.018+.05*(1+noise()):.16+.3*(1+noise()));
    age=0;
    pop=.1+.5*((1+noise())/2)**3;
    bite=70+90*(1+noise());
  }
  age+=1/hz;
  const grain=rise(age,.0012)*decay(age,bite)*pop;
  return lick(flame(noise()))*Math.max(.2,.75+55*sway(noise()))+grain*(ember(noise())*3.4+.1*sine(age,1150));
},{crossfade:.85});

// The sounds below were made first. This keeps them identical.
seed = 2051545025;
// Heel, toe and a short brush through wet leaves. Landing has a second contact.
for(let i=0;i<5;i++){
  const landing=i===4;
  const earth=band(56,245+13*i),sole=band(240,850+100*i),moss=band(750,2190);
  wav(landing?'land':'step'+i,landing?0.48:0.31,t=>{
    const heel=rise(t,0.019)*decay(t,19);
    const toe=Math.max(0,t-(landing?0.051:0.068+0.007*i));
    const press=heel+(landing?0.91:0.49)*rise(toe,0.022)*decay(toe,24);
    const brush=rise(t,0.046)*decay(t,14)*(0.83+0.17*sine(t,37+i));
    return press*(earth(noise())*3.4+sole(noise())*0.91)+
      brush*(moss(noise())*0.38)+heel*sine(t,93-i*3-70*t)*0.14;
  });
}

// A felt mallet. The upper partials fade before the fundamental and its echo.
function chime(t,f) {
  if(t<0) return 0;
  return rise(t,0.034)*(0.39*sine(t,f)*decay(t,1.28)+0.15*sine(t,f*2.003)*decay(t,2.3)+
    0.062*sine(t,f*2.979)*decay(t,4.8)+0.037*sine(t,f*4.16)*decay(t,7.4)+
    0.11*sine(t,f*0.502)*decay(t,1.68));
}
wav('bell',5.4,t=>chime(t,246.94)+0.16*chime(t-0.113,247.67)+0.095*chime(t-0.237,246.2));
wav('spark',0.82,t=>0.48*chime(t*3.2,137.5)+0.23*chime((t-0.079)*4.1,161));
wav('return',4.2,t=>[220,329.63,440,554.37].reduce((v,f,i)=>v+chime(t-i*0.236,f)*0.62,0));
const twig=band(220,1380),rustle=band(340,2050);
wav('branch',1.45,t=>{
  const snap=[0,0.068,0.23,0.49].reduce((v,x,i)=>t>x?v+rise(t-x,0.009)*decay(t-x,20+6*i):v,0);
  return snap*(twig(noise())*1.21+0.15*sine(t,153))+rustle(noise())*0.17*rise(t,0.065)*decay(t,3);
});

// Low breath and a pair of hollow wooden taps. No voice recordings.
const throat=band(76,420), mist=band(430,1180);
wav('inhale',1.76,t=>{
  const envelope=rise(t,.36)*rise(1.76-t,1.23);
  const phase=tau*(93*t-9*t*t+0.085*sine(t,4.2));
  return envelope*(1.24*throat(noise())+.26*mist(noise())+.14*Math.sin(phase)+.054*Math.sin(phase*1.51));
});
const grit=band(155,980);
wav('knock',.83,t=>[0,.107].reduce((v,x,i)=>{
  const u=t-x;
  return u<0?v:v+rise(u,.012)*decay(u,9+i*4)*(.33*sine(u,231-i*59)+.11*sine(u,404-i*26)+.88*grit(noise()));
},0));

// Listener presence. Appended last so the shared noise seed keeps older files identical.
const soil=band(38,190), root=band(210,1250);
wav('tread',.72,t=>{
  const u=Math.max(0,t-.09);
  return rise(t,.016)*decay(t,10)*(3.1*soil(noise())+.62*sine(t,58-22*t))+
    rise(u,.03)*decay(u,15)*.55*root(noise());
});
// Two dull beats. The second is softer.
wav('heart',.62,t=>[0,.19].reduce((v,x,i)=>{
  const u=t-x;
  return u<0?v:v+rise(u,.014)*decay(u,17+5*i)*(.92-.3*i)*(Math.sin(tau*(62*u-46*u*u))+.3*Math.sin(tau*94*u));
},0));
// A hollow wooden roar: falling detuned tones, flutter and breath.
const maw=band(170,900), hiss=band(900,3600);
wav('roar',2.1,t=>{
  const env=rise(t,.11)*rise(2.1-t,1.5);
  const phase=tau*(168*t-29*t*t+.55*sine(t,5.3));
  const flutter=.66+.34*sine(t,27-5*t);
  const tone=Math.sin(phase)+.62*Math.sin(phase*1.059)+.45*Math.sin(phase*2.13)+.3*Math.sin(phase*3.31);
  return env*flutter*(.34*tone+1.35*maw(noise())+.5*hiss(noise())*rise(1.1-t,.9));
});
// The thief. Five quick titters, then a startled squeak. Synthesized, no voices.
const nose=band(900,3100);
wav('giggle',.96,t=>[0,.13,.25,.38,.53].reduce((v,x,i)=>{
  const u=t-x;
  if(u<0) return v;
  const f=690-38*i, phase=tau*(f*u+260*u*u)+.5*sine(u,44);
  return v+rise(u,.018)*decay(u,17)*(.46*Math.sin(phase)+.2*Math.sin(phase*2.01)+.09*Math.sin(phase*3.03)+.3*nose(noise()));
},0));
wav('squeak',.52,t=>{
  const phase=tau*(520*t+1150*t*t-900*t*t*t)+1.1*sine(t,31);
  return rise(t,.02)*rise(.52-t,.3)*(.5*Math.sin(phase)+.23*Math.sin(phase*1.99)+.14*nose(noise()));
});
// A mushroom that screams like a kettle with an opinion.
const steam=band(1400,4200);
wav('shriek',1.35,t=>{
  const env=rise(t,.05)*rise(1.35-t,.45);
  const phase=tau*(610*t+240*t*t-95*t*t*t)+2.3*sine(t,13)+.7*sine(t,57);
  return env*(.42*Math.sin(phase)+.27*Math.sin(phase*1.5)+.16*Math.sin(phase*2.02)+.3*steam(noise()));
});

// Night life of the forest. All of it synthesized, no recordings.
// A tawny owl: one long hoo, a pause, a short hu and a trembling answer.
// Breathy and sliding, because an even tone at 300 Hz is a steam whistle.
const breath=band(600,1300);
wav('owl',3.4,t=>[[0,.62,760,0],[1.5,.13,735,0],[1.84,1.3,790,1]].reduce((v,[x,len,f,shiver])=>{
  const u=t-x;
  if(u<0||u>len) return v;
  const k=u/len, phase=tau*(f*u+f*.05*len*Math.sin(Math.PI*k)/Math.PI-f*.045*len*k*k*k);
  const tremble=shiver?1-.62*(1-.5*k)*(.5+.5*Math.cos(tau*(12.5*u-1.2*u*u))):1;
  return v+rise(u,.09)*rise(len-u,len*.5)*tremble*(.34*Math.sin(phase)+.02*Math.sin(2*phase)+.3*breath(noise()));
},0));
seed = 4160509462;
// Stick and slip of two trunks leaning on each other.
const timber=band(240,1150); let slip=0, ring1=0;
wav('creak',2.5,t=>{
  const rate=17+24*Math.sin(Math.PI*t/2.5)**2+5*sine(t,1.7);
  slip+=rate/hz;
  if(slip>=1) { slip-=1; ring1=1; }
  ring1*=decay(1/hz,95);
  const body=.5*sine(t,214+9*sine(t,.6))+.34*sine(t,371)+.2*sine(t,655);
  return rise(t,.5)*rise(2.5-t,.9)*ring1*(body+1.3*timber(noise()))*.95;
});
// Something small moves through wet leaves and stops.
const brush=band(700,3600), low=band(160,620);
wav('rustle',1.25,t=>{
  const steps=[0,.17,.31,.52,.78].reduce((v,x,i)=>t>x?v+rise(t-x,.03)*decay(t-x,13+2*i)*(1-.1*i):v,0);
  return steps*(.95*brush(noise())+.8*low(noise()));
});
// A frog with a low opinion of everybody.
wav('frog',1.1,t=>[0,.3,.66].reduce((v,x,i)=>{
  const u=t-x, len=.2+.04*i;
  if(u<0||u>len) return v;
  const grain=Math.max(0,Math.sin(tau*(46-22*u)*u))**3;
  return v+rise(u,.02)*rise(len-u,.06)*grain*(.5*sine(u,410-170*u)+.34*sine(u,905)+.16*sine(u,1390));
},0));
// Wings leave a branch.
const air=band(260,1900);
wav('wings',1.05,t=>rise(t,.03)*decay(t,2.4)*Math.max(0,Math.sin(tau*(13*t-2.4*t*t)))**2*air(noise())*2.5);
// Far away, from late in the night. A hollow trunk sings in the wind.
const hole=band(130,520);
wav('moan',3.9,t=>{
  const f=147+34*Math.sin(Math.PI*t/3.9), p=tau*(147*t-34*3.9/Math.PI*(Math.cos(Math.PI*t/3.9)-1));
  return rise(t,1.1)*rise(3.9-t,1.7)*(.34*Math.sin(p)+.19*Math.sin(p*1.503+.3*sine(t,3.1))+.09*Math.sin(p*2.01)+.65*hole(noise())*f/180);
});
// Crickets: three soloists, each with its own pitch, tempo and ear.
const choir=[[3650,.83,.15,.8],[4120,1.07,.5,.3],[3880,1.31,.9,.55]];
wav('crickets',12,t=>{
  const out=[0,0];
  for(const [f,gap,shift,pan] of choir) {
    const u=(t+shift)%gap, song=.5+.5*sine(t+shift*9,.083*Math.round(1+2*shift));
    if(u>.3) continue;
    const pulse=Math.max(0,sine(u,27))**2*rise(u,.05)*rise(.3-u,.1);
    const v=pulse*(.3+.7*song)*(.46*sine(t,f)+.13*sine(t,f*1.007));
    out[0]+=v*pan; out[1]+=v*(1-pan);
  }
  return out;
},{crossfade:1,channels:2});
// The brew. Fat bubbles at uneven moments.
const broth=band(80,340); let wait=0, since=9, pitch=200;
wav('bubbles',8,t=>{
  if(t>=wait) { wait=t+.06+.25*((1+noise())/2); since=0; pitch=150+90*(1+noise()); }
  since+=1/hz;
  return .5*broth(noise())+rise(since,.006)*decay(since,26)*.34*Math.sin(tau*(pitch*since+900*since*since));
},{crossfade:.7});
// The hugger. Two dry knocks with a creak between them: one step of a root.
const root1=band(180,900);
let twist=0, tick=0;
wav('creep',.42,t=>{
  twist+=(34+60*t)/hz;
  if(twist>=1) { twist-=1; tick=1; }
  tick*=decay(1/hz,160);
  const knock1=decay(t,42)*(.5*sine(t,173)+.3*sine(t,402))+(t>.2?decay(t-.2,55)*(.34*sine(t-.2,226)+.2*sine(t-.2,517)):0);
  return rise(t,.003)*rise(.42-t,.05)*(knock1+.5*tick*Math.sin(Math.PI*t/.42)*root1(noise())*2.4);
});
// A hollow, happy hum. Mm-mm-MMM.
const belly=band(140,700);
wav('hum',2.1,t=>[[0,.42,147],[.5,.42,165],[1.,1.,196]].reduce((v,[x,len,f],i)=>{
  const u=t-x;
  if(u<0||u>len) return v;
  const p=tau*(f*u+.9*Math.sin(tau*5.6*u)/5.6*(i===2?1.6:.5))-tau*9*u*u*(i===2?1:0);
  const reed=Math.sin(p)+.5*Math.sin(2*p+.4)+.3*Math.sin(3*p)+.16*Math.sin(5*p);
  return v+rise(u,.07)*rise(len-u,.14)*(.3*reed+.25*belly(noise()));
},0));
// It lets go with a plop.
wav('pop',.5,t=>{
  const f=150+900*t, body=rise(t,.004)*decay(t,17)*Math.sin(tau*(150*t+450*t*t));
  const second=t>.12?decay(t-.12,24)*.4*Math.sin(tau*(330*(t-.12)+700*(t-.12)**2)):0;
  return .75*body+second+.1*decay(t,50)*noise()*f/600;
});
// Oh! Caught in the act, feet pattering away.
const patter=band(300,1500);
wav('shy',1.2,t=>{
  const gasp=t<.34?rise(t,.03)*rise(.34-t,.12)*(.42*Math.sin(tau*(330*t+620*t*t))+.14*Math.sin(tau*(660*t+1240*t*t))+.12*belly(noise())):0;
  const steps=t>.36?Math.max(0,Math.sin(tau*7.5*(t-.36)))**6*decay(t-.36,1.8)*(1.5*patter(noise())+.3*sine(t,210)):0;
  return gasp+steps*rise(1.2-t,.2);
});
// The mire. A foot goes in, water closes over it. Two of them, never the same.
const wash=band(350,2600), gulp=band(140,620);
for(const [i,f,len] of [[0,210,.5],[1,172,.58]]) wav('splash'+i,len,t=>{
  const slap=rise(t,.004)*decay(t,26)*wash(noise())*2.3;
  const swell=rise(t,.05)*decay(t,8.5)*(.8+.4*sine(t,11+3*i))*gulp(noise())*2.2;
  const drop=t>.16?decay(t-.16,30)*.3*Math.sin(tau*(f*2*(t-.16)+1900*(t-.16)**2)):0;
  return rise(len-t,.08)*(slap+swell+drop+.22*decay(t,20)*Math.sin(tau*(f*t-160*t*t)));
});
// Something below lets out one fat bubble, then a small one.
wav('bloop',.9,t=>{
  const big=rise(t,.01)*decay(t,11)*.6*Math.sin(tau*(118*t+260*t*t));
  const small=t>.34?rise(t-.34,.005)*decay(t-.34,21)*.36*Math.sin(tau*(255*(t-.34)+900*(t-.34)**2)):0;
  return big+small+.25*decay(t,14)*gulp(noise());
});
