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
function wav(name,seconds,fn,{crossfade=0,channels=1,seamless=false}={}) {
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
      } else if(!overlap && !seamless) v*=rise(i/hz,0.004)*rise((n-i)/hz,0.036);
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

// One sound for one meaning. These replaced the staff's spark, the thief's
// voice and a few forest sounds that used to speak for somebody else.
seed = 2718281828;
const click=band(900,3800), cloth=band(500,2600), stone=band(260,1100), leafy=band(1100,5200), bubble=band(140,620);
// Glass that rings only for a moment: partials of a small cup, not a beep.
const glass=(t,f,rate=9)=>t<0?0:rise(t,.006)*(.5*sine(t,f)*decay(t,rate)+.27*sine(t,f*2.32)*decay(t,rate*1.7)+.14*sine(t,f*4.25)*decay(t,rate*3));
// Interface: a fingertip on wood, a light touch, a page of the diary.
wav('tap',.16,t=>decay(t,46)*(.42*sine(t,392)+.24*sine(t,811))+decay(t,120)*1.5*click(noise()));
wav('touch',.09,t=>rise(t,.006)*decay(t,62)*(.5*cloth(noise())+.13*sine(t,520)));
wav('page',.42,t=>{
  const lift=rise(t,.07)*rise(.27-t,.16), fall=t>.22?rise(t-.22,.012)*decay(t-.22,26):0;
  return leafy(noise())*(1.15*lift*(.7+.3*sine(t,31))+1.1*fall)+.5*fall*cloth(noise());
});
// An ingredient comes up from the moss, drops into the brew, the brew is done.
wav('pluck',.34,t=>decay(t,70)*1.2*cloth(noise())+.62*rise(t,.008)*decay(t,15)*Math.sin(tau*(262*t+330*t*t)));
wav('drop',.95,t=>{
  const fall=rise(t,.006)*decay(t,15)*.7*Math.sin(tau*(330*t-260*t*t));
  const fizz=[.17,.26,.33,.45,.58].reduce((v,x,i)=>{
    const u=t-x; return u<0?v:v+rise(u,.006)*decay(u,34)*(.34-.045*i)*Math.sin(tau*((240+62*i)*u+1300*u*u));
  },0);
  return fall+fizz+rise(t,.01)*decay(t,7)*.9*bubble(noise());
});
wav('brewed',1.9,t=>rise(t,.05)*decay(t,2.6)*1.1*bubble(noise())*(.6+.4*sine(t,9))+[0,.14,.28,.5].reduce((v,x,i)=>v+.55*glass(t-x,[392,493.9,587.3,784][i],3.6),0));
// A bell that is not allowed to ring: the clapper is wrapped in moss.
wav('muffled',.55,t=>rise(t,.006)*decay(t,16)*(.55*sine(t,173)+.22*sine(t,389))+decay(t,38)*1.7*stone(noise()));
// The door of light opens: air is drawn in, then it holds.
const band1=band(420,2400);
wav('portal',2.6,t=>{
  const pull=rise(t,1.)*rise(2.6-t,1.3);
  return pull*.85*band1(noise())*(.7+.3*sine(t,6.5))+[.55,.72,.94].reduce((v,x,i)=>v+.6*glass(t-x,[329.6,440,659.3][i],2.1),0);
});
// Dawn came too early. Three steps down, out of breath.
wav('dusk',2.4,t=>[0,.42,.9].reduce((v,x,i)=>{
  const u=t-x, f=[311.1,261.6,196][i];
  return u<0?v:v+rise(u,.05)*decay(u,2.4)*.42*(Math.sin(tau*(f*u-5*u*u))+.34*Math.sin(tau*2.01*f*u)*decay(u,3));
},0)+.3*rise(t,.3)*rise(2.4-t,1.4)*bubble(noise()));
// A spell goes out of the staff. The other one trips over its own feet.
wav('cast',.85,t=>{
  const sweep=rise(t,.05)*decay(t,6)*(1.3*click(noise())+.2*Math.sin(tau*(420*t+760*t*t)));
  return sweep+.75*glass(t-.1,659.3,6)+.5*glass(t-.17,987.8,7);
});
wav('misfire',.95,t=>{
  const wob=Math.sin(tau*(330*t-120*t*t+1.3*sine(t,9)/9));
  const puff=t>.5?rise(t-.5,.01)*decay(t-.5,17)*2.1*cloth(noise()):0;
  return rise(t,.03)*rise(.62-t,.2)*(.42*wob+.17*Math.sin(tau*(495*t-190*t*t)))+puff;
});
// A note in the diary of the first night: a pencil ticks a line off.
wav('tick',.3,t=>{
  const a=rise(t,.01)*rise(.1-t,.04), b=rise(t-.11,.01)*rise(.27-t,.1);
  return 1.5*leafy(noise())*(.8*a+b)*(.8+.2*sine(t,83))+.16*glass(t-.11,1046,16);
});
// A fallen star, thin and high, with dust trailing after it.
wav('star',1.6,t=>[0,.07,.16,.27,.41].reduce((v,x,i)=>v+(.5-.07*i)*glass(t-x,[1318.5,1174.7,987.8,880,659.3][i],5.5),0)+.3*rise(t,.02)*decay(t,4)*leafy(noise()));
// The smallest voices: mushrooms on parade, a hedgehog, a broom.
wav('peep',.3,t=>rise(t,.014)*rise(.3-t,.18)*(.5*Math.sin(tau*(640*t+500*t*t)+.5*sine(t,36))+.1*click(noise())));
// Somebody who looks like a friend laughs, and it is not your friend.
wav('cackle',1.5,t=>[0,.19,.36,.51,.64,.76,.87].reduce((v,x,i)=>{
  const u=t-x, f=395-19*i;
  if(u<0) return v;
  const p=tau*(f*u-210*u*u)+1.5*sine(u,61);
  return v+rise(u,.014)*decay(u,15)*(.36*Math.sin(p)+.25*Math.sin(p*1.49)+.15*Math.sin(p*2.52)+.5*stone(noise()));
},0));
// A gust runs along the lane and takes the lanterns with it.
const gusty=band(420,1500), gusty2=band(500,1900);
wav('gust',2.8,t=>{
  const blow=rise(t,.7)*rise(2.8-t,1.9);
  return blow*(2.1*gusty2(gusty(noise()))*(.75+.25*sine(t,3.3))+.5*leafy(noise())*blow*(.6+.4*sine(t,11)));
});
// A mage is pulled over the ground by the collar.
const heels=band(210,1400);
wav('drag',1.5,t=>rise(t,.08)*rise(1.5-t,.4)*(1.5*heels(noise())*(.35+.65*Math.max(0,sine(t,2.67))**2)+.5*cloth(noise())*(.6+.4*sine(t,19))));
// A will-o'-the-wisp takes fright and is off.
wav('moth',.6,t=>rise(t,.02)*decay(t,5)*Math.max(0,Math.sin(tau*(24*t-9*t*t)))**2*2.1*leafy(noise())+.14*glass(t,740,12));
// A lamp, a knot or a trap of the night's task is done.
wav('handbell',1.5,t=>rise(t,.004)*(.34*sine(t,587.3)*decay(t,3.6)+.2*sine(t,1409)*decay(t,6)+.1*sine(t,2290)*decay(t,11)+.09*sine(t,591)*decay(t,2.9)));
// The old witch grumbles in her sleep, then she is awake.
const snore=band(240,900);
wav('grumble',1.9,t=>{
  const u=t%.95, air1=rise(u,.3)*rise(.95-u,.35);
  const purr=Math.max(0,Math.sin(tau*(31-9*u)*u))**2;
  return air1*(purr*(1.5*snore(noise())+.3*sine(t,233))+.16*snore(noise()));
});
wav('scold',1.8,t=>[0,.3,.52,.9].reduce((v,x,i)=>{
  const u=t-x, len=[.24,.17,.3,.75][i], f=[330,392,349,466][i];
  if(u<0||u>len) return v;
  const p=tau*(f*u-f*.28*u*u/len)+.9*sine(u,43);
  return v+rise(u,.025)*rise(len-u,len*.5)*(.3*Math.sin(p)+.24*Math.sin(2*p)+.2*Math.sin(3.02*p)+.1*Math.sin(5*p)+.7*click(noise()));
},0));

// The camp tune, only for the menu and the fitting room: a music box and a
// plucked string in three-four time. Every tail wraps over the seam.
const beat=.66, bars=16, turn=Math.round(bars*3*beat*hz), tune=[new Float32Array(turn),new Float32Array(turn)];
const freq=m=>440*2**((m-69)/12);
function pluck(at,midi,loud,pan,box) {
  const from=Math.round(at*beat*hz), f=freq(midi), len=Math.round((box?2.6:1.5)*hz);
  for(let i=0;i<len;i++) {
    const t=i/hz, v=loud*rise(t,.005)*rise((len-i)/hz,.2)*(box?
      .6*sine(t,f)*decay(t,2.5)+.16*sine(t,f*3.01)*decay(t,7)+.07*sine(t,f*6.2)*decay(t,16):
      .62*sine(t,f)*decay(t,4.2)+.3*sine(t,f*2)*decay(t,6)+.13*sine(t,f*3)*decay(t,9));
    const k=(from+i)%turn, late=(k+Math.round(.19*hz))%turn;
    tune[0][k]+=v*(1-pan); tune[1][k]+=v*pan;
    // One soft answer from the trees on the other side.
    tune[0][late]+=.2*v*pan; tune[1][late]+=.2*v*(1-pan);
  }
}
const chords={Am:[45,60,64],Dm:[50,62,65],E:[52,59,68],F:[53,60,69],C:[48,60,67],G:[55,59,67]};
'Am Am Dm E Am F Dm E C G Am F Dm Am E Am'.split(' ').forEach((name,bar)=>{
  const [low,a,b]=chords[name];
  pluck(bar*3,low,.34,.45,false);
  pluck(bar*3+1,a,.15,.3,false); pluck(bar*3+1,b,.12,.3,false);
  if(bar%4!==3) { pluck(bar*3+2,a,.11,.36,false); pluck(bar*3+2,b,.1,.36,false); }
});
for(const [at,midi] of [[0,76],[1,72],[2,69],[3,71],[4,72],[6,74],[7,77],[8,74],[9,71],[10.5,68],
  [12,69],[13,72],[14,76],[15,77],[16,76],[17,72],[18,74],[19.5,69],[21,68],[22,71],
  [24,79],[25,76],[26,72],[27,74],[28,71],[30,72],[31,76],[32,81],[33,77],[34.5,76],
  [36,74],[37,77],[38,81],[39,76],[40,72],[42,71],[43,74],[44,68],[45,69]]) pluck(at,midi,.27,.62,true);
wav('camp',turn/hz,t=>{const i=Math.min(turn-1,Math.round(t*hz)); return [tune[0][i],tune[1][i]];},{channels:2,seamless:true});

// Gestures of the mages, 0.34.0. Breath, cloth and lips, no recorded voice.
seed = 1414213562;
const lips=band(1700,5600), robe=band(450,2300), chest=band(260,1250), heel2=band(150,800);
// Psst, psst! And a wave of the sleeve.
wav('call',.95,t=>[0,.3].reduce((v,x,i)=>{
  const u=t-x; if(u<0||u>.26) return v;
  return v+(rise(u,.004)*decay(u,70)*.8+rise(u,.05)*rise(.26-u,.12)*.62)*lips(noise())*2.2*(1+.1*i);
},0)+.5*rise(t-.1,.2)*rise(.95-t,.4)*robe(noise())*(.5+.5*sine(t,5.5)));
wav('hush',1.15,t=>rise(t,.09)*rise(1.15-t,.75)*1.25*lips(noise())*(.9+.1*sine(t,13)));
// An arm flies out and the sleeve snaps.
wav('aim',.5,t=>rise(t,.05)*decay(Math.max(0,t-.09),13)*1.9*robe(noise())+(t>.12?decay(t-.12,60)*.9*click(noise()):0));
// A breath is drawn in and held.
wav('hark',1.3,t=>rise(t,.7)*rise(1.3-t,.3)*(.95*chest(noise())+.3*lips(noise())*t));
// Nyah, nyah, nyah. Nasal and proud of it.
wav('tease',1.3,t=>[[0,.27,294],[.3,.27,392],[.6,.52,311]].reduce((v,[x,len,f])=>{
  const u=t-x; if(u<0||u>len) return v;
  const p=tau*(f*u+18*Math.sin(Math.PI*u/len)/Math.PI)+.5*sine(u,11);
  const open=.4+.6*rise(u,.1);
  return v+rise(u,.03)*rise(len-u,.09)*(.26*Math.sin(p)+.25*open*Math.sin(2*p+.3)+.24*open*Math.sin(3*p)+.13*Math.sin(5*p+.7)+.16*chest(noise()));
},0));
// Boots keep time and somebody hums along.
wav('jig',3,t=>{
  const step=.4189, n=Math.floor(t/step), u=t-n*step, notes=[392,440,494,392,523,494,440], f=notes[n%7];
  const stomp=rise(u,.006)*decay(u,22)*(2.1*heel2(noise())+.4*sine(u,n%2?118:96));
  const hum=rise(u,.05)*rise(step-u,.14)*(.2*sine(u,f)+.13*sine(u,2*f)+.06*sine(u,3*f));
  return rise(3-t,.25)*(stomp*.8+hum);
});

// Bowscrape, the polite one, 0.35.0.
seed = 2236067977;
const bowThroat=band(420,1500), bowHide=band(500,2400), bowPalm=band(380,2100), bowSilk=band(500,2600), bowTongue=band(1500,4500);
// Ahem-hem.
wav('ahem',1,t=>[[0,.24,88],[.36,.34,79]].reduce((v,[x,len,f],i)=>{
  const u=t-x; if(u<0||u>len) return v;
  const grain=Math.max(0,Math.sin(tau*(f*u-28*u*u)))**3;
  return v+rise(u,.012)*rise(len-u,.12)*(grain*(.5*sine(u,520-160*u)+.26*sine(u,1180))+.75*bowThroat(noise())*decay(u,9))*(i?1:.85);
},0));
let bowStrain=0, bowSnapd=0;
wav('boot',.3,t=>{
  bowStrain+=(140-260*t)/hz;
  if(bowStrain>=1) { bowStrain-=1; bowSnapd=1; }
  bowSnapd*=decay(1/hz,420);
  return rise(t,.02)*rise(.3-t,.1)*(bowSnapd*1.5*bowHide(noise())+(t<.06?.9*decay(t,45)*chest(noise()):0));
});
// Thick gloves.
wav('gloves',.35,t=>{ const p=bowPalm(noise()); return rise(t,.001)*decay(t,55)*2.6*p+(t>.012?decay(t-.012,38)*1.1*p:0); });
// A sweep of the tails, then the bucket comes off.
wav('flourish',1.1,t=>{
  const s=bowSilk(noise()), u=t-.42;
  const sweep=rise(t,.16)*rise(.55-t,.3)*1.5*s*(t<.55?1:0);
  const pail=u>0?decay(u,9)*(.3*sine(u,640)+.2*sine(u,1013)+.14*sine(u,1687))*rise(u,.002)+decay(u,70)*.5*s:0;
  return sweep+pail;
});
wav('tuttut',.7,t=>[0,.2,.4].reduce((v,x)=>{ const u=t-x; return u<0?v:v+rise(u,.001)*decay(u,90)*(2.2*bowTongue(noise())+.35*sine(u,1900-4000*u)); },0));

// A friend shaped like a mushroom is thrown and lands, 0.35.0.
seed = 1414213562;
const lobAir=band(300,2300), lobCap=band(180,1100), lobWet=band(500,2800);
wav('lob',.65,t=>rise(t,.05)*rise(.65-t,.35)*(1.5*lobAir(noise())*(.5+.5*Math.sin(tau*(5*t+5*t*t)))+.16*sine(t,330+520*t)*(.6+.4*sine(t,13))));
wav('splat',.45,t=>{ const n=noise(); return decay(t,24)*2.1*lobCap(n)+rise(t,.004)*decay(t,13)*.9*lobWet(n)*(.55+.45*sine(t,31))+.5*rise(t,.003)*decay(t,17)*sine(t,210-170*t); });

// A wooden chest with teeth snaps its lid, twice and with a squeak of hinges.
seed = 1732050807;
const chestWood=band(140,900), chestTeeth=band(1400,4200);
wav('chomp',.62,t=>[0,.19].reduce((v,x,i)=>{ const u=t-x-.08; return u<0?v:v+(i?1:.7)*rise(u,.002)*(decay(u,26)*2.3*chestWood(noise())+decay(u,60)*1.1*chestTeeth(noise())+decay(u,30)*.3*sine(u,168-120*u)); },0)+.13*rise(t,.03)*rise(.62-t,.1)*(t<.1||t>.36?1:.2)*sine(t,410+160*Math.sin(tau*3*t))*(.5+.5*sine(t,47)));

// The bag toad: a croak, a gulp, a burp from a very full belly and wet feet.
seed = 1259921049;
const toadThroat=band(320,1500), toadBelly=band(130,620), toadWet=band(500,2600);
wav('croak',.55,t=>[0,.21].reduce((v,x,i)=>{ const u=t-x; if(u<0||u>.3) return v;
  const beat=Math.max(0,sine(u,38+9*i))**3; return v+rise(u,.02)*rise(.3-u,.12)*beat*(1.5*toadThroat(noise())+.42*sine(u,470+70*i)+.24*sine(u,905)); },0));
wav('gulp',.38,t=>{ return rise(t,.03)*rise(.38-t,.1)*(.5*Math.sin(tau*(190*t+1040*t*t*t))*(t<.26?1:decay(t-.26,40))+.5*toadBelly(noise()))+(t>.25?decay(t-.25,60)*.9*toadWet(noise()):0); });
wav('burp',1.15,t=>{ const wob=74+16*Math.sin(tau*2.1*t)-18*t; const beat=Math.max(0,sine(t,wob))**2;
  return rise(t,.05)*rise(1.15-t,.35)*(beat*(3.2*toadBelly(noise())+.55*sine(t,262-40*t)+.3*sine(t,540-90*t))+.28*toadWet(noise())*beat); });
wav('plap',.16,t=>rise(t,.002)*(decay(t,46)*1.6*toadWet(noise())+decay(t,60)*.9*toadBelly(noise())));

// The hunters at home in the dark, 0.36.0: throats, teeth and wet skin. No
// even tone anywhere, every voice breaks, breathes or stumbles.
seed = 1618033988;
const huntThroat=band(260,1700), huntAir=band(1500,5200), huntWet=band(600,2800), huntWood=band(300,2600), huntWeight=band(110,520);
// Dry clicks deep in a throat, they speed up and stop dead.
const clickAt=(()=>{ let x=.04, step=.15; const out=[]; while(x<1.25) { out.push(x); step*=.875; x+=Math.max(.021,step); } return out; })();
wav('clicks',1.6,t=>{ const n=noise(), a=huntThroat(n), b=huntAir(n); let v=0;
  for(const [i,x] of clickAt.entries()) { const u=t-x; if(u>=0&&u<.07) v+=(.55+.45*Math.sin(i*2.3)**2)*decay(u,95)*(2.1*a+.5*sine(u,760+34*i)+.9*b); }
  return v+.2*rise(t-1.2,.05)*rise(1.6-t,.3)*b; });
// A breath let out through many teeth.
wav('hiss',1.7,t=>rise(t,.12)*rise(1.7-t,.9)*(1.15*huntAir(noise())*(.55+.45*Math.max(0,sine(t,27+9*t))**2)+.5*huntThroat(noise())*rise(t,.5)));
// The chase begins: a scream that tears in the middle.
wav('screech',1.9,t=>{ const f=690+560*Math.sin(Math.PI*Math.min(1,t/1.1))-260*t, n=noise();
  const rough=.45+.55*Math.sign(sine(t,61+38*t))*rise(t,.2), tear=t>.62&&t<.74?.25:1;
  const p=tau*(f*t)+2.6*sine(t,143)+1.4*sine(t,37);
  return tear*rise(t,.035)*rise(1.9-t,.85)*(rough*(.3*Math.sin(p)+.2*Math.sin(1.51*p)+.13*Math.sin(2.27*p))+1.1*huntThroat(n)+.45*huntAir(n)); });
// The snuffer: a greedy nose in the leaves, then a snort.
wav('sniffs',1.7,t=>{ const a=huntThroat(noise()), b=huntAir(noise());
  let v=0; for(const [i,x] of [0,.17,.33,.5,.69].entries()) { const u=t-x, len=.11+.01*i; if(u>=0&&u<len) v+=rise(u,.03)*rise(len-u,.02)*(.8+.1*i)*(1.1*b+.8*a); }
  const u=t-1.02; return v+(u>0?rise(u,.02)*decay(u,7)*(1.9*a*(.5+.5*Math.max(0,sine(u,41-22*u)))+.5*b):0); });
// The gazer: an eyelid the size of a shield closes and opens, wet.
wav('blink',.8,t=>[0,.3].reduce((v,x,i)=>{ const u=t-x-.03; return u<0?v:v+rise(u,.006)*(decay(u,i?16:28)*1.9*huntWet(noise())+decay(u,38)*.35*Math.sin(tau*(i?240*u+900*u*u:520*u-700*u*u))); },0));
// Dry wood gives way under somebody heavy. Twice, the second one is careful.
wav('snap',.9,t=>[0,.055,.43].reduce((v,x,i)=>{ const u=t-x; return u<0?v:v+[1,.6,.45][i]*rise(u,.001)*(decay(u,70)*2.4*huntWood(noise())+decay(u,24)*.7*leafy(noise())+decay(u,45)*.5*huntWeight(noise())); },0));
// A heel on a greasy cap: a squeak, a swish of the arms, then the seat.
wav('slip',1.05,t=>{ const w=huntWet(noise()), u=t-.62;
  return rise(t,.01)*rise(.22-t,.08)*(.4*Math.sin(tau*(520*t+2600*t*t))+.9*w)+rise(t-.16,.1)*rise(.62-t,.12)*.85*w*(.5+.5*sine(t,11))+(u>0?decay(u,19)*2.5*huntWeight(noise())+decay(u,11)*.9*w*rise(u,.004):0); });
// The same happens to three metres of bones.
wav('tumble',2.1,t=>{ const a=huntWeight(noise()), b=huntWood(noise()); let v=rise(t,.01)*rise(.3-t,.1)*.4*Math.sin(tau*(300*t+1300*t*t));
  for(const [x,l] of [[.34,1],[.47,.62],[.6,.5],[.79,.34],[.95,.24],[1.2,.15],[1.31,.12]]) { const u=t-x; if(u>=0) v+=l*(decay(u,17)*2.8*a+decay(u,42)*1.3*b+decay(u,30)*.3*sine(u,210+500*(1-l))); } return v; });
// And it is embarrassed.
wav('yelp',.9,t=>{ const p=tau*(620*t-330*t*t)+1.2*sine(t,31); const breaks=t<.2?1:.55+.45*Math.sign(sine(t,23));
  return rise(t,.03)*rise(.9-t,.5)*breaks*(.33*Math.sin(p)+.2*Math.sin(2*p)+.6*huntThroat(noise())); });

// Teeth, 0.37.0. A dog with a slipper the size of a mage: three attacks with
// cloth giving way, and short snorts for a better hold in between.
seed = 1123581321;
const mawThroat=band(190,1300), mawEdge=band(900,3400), mawCloth=band(1300,5600), mawChest=band(110,480);
wav('maul',3.5,t=>{ const n=noise(), a=mawThroat(n), b=mawEdge(n), c=mawCloth(noise()), d=mawChest(n);
  const third=(t%1.1333)/1.1333, hold=t<.3?0:third<.28?1:0, drive=t<.1?0:hold?.3:rise(third-.24,.12)*rise(1.02-third,.14);
  const whip=Math.abs(sine(t,2.1+.15*t)), f=92+34*whip+22*Math.sin(t*5.3)+12*noise()*.2;
  const grain=Math.max(0,Math.sin(tau*f*t+1.7*sine(t,23)))**2;
  let v=drive*(grain*(2.5*a+1.5*b)+.9*d*(.5+whip))+(t<.34?rise(t,.004)*decay(t,11)*(2.2*d+1.6*b):0);
  for(const x of [.52,.78,1.02,1.66,1.9,2.14,2.78,2.99,3.2]) { const u=t-x; if(u>=0&&u<.24) v+=rise(u,.03)*rise(.24-u,.08)*1.5*c*(.35+.65*Math.max(0,sine(u,64+90*u))); }
  if(hold) v+=.9*a*Math.max(0,sine(t,8.6))**2;
  return .8*v*rise(3.5-t,.2); });
// A hot tongue in a gallop: in and out.
wav('pant',.4,t=>{ const a=huntAir(noise()), b=mawThroat(noise());
  return rise(t,.03)*rise(.2-t,.09)*(1.2*a+1.3*b)*(t<.2?1:0)+(t>.2?rise(t-.2,.03)*rise(.4-t,.12)*(.6*a+1.1*b*(.6+.4*sine(t,47))):0); });
// Out cold: the blood in the own ears, a slow heart, claws that run away.
wav('faint',5.2,t=>{ const n=noise(), air=huntAir(n), low=mawChest(n);
  let v=.09*rise(t,.25)*decay(t,.55)*(Math.sin(tau*2310*t+2.2*sine(t,.7))+.5*Math.sin(tau*2337*t))+.1*rise(t,.4)*rise(5.2-t,.9)*air*(.6+.4*sine(t,.6));
  for(const x of [.25,.52,1.35,1.63,2.55,2.84,3.75,4.02]) { const u=t-x; if(u>=0&&u<.3) v+=rise(u,.01)*decay(u,15)*(.55*Math.sin(tau*(74*u-50*u*u))+1.5*low); }
  for(let i=0;i<11;i++) { const u=t-.3-i*.21; if(u>=0&&u<.1) v+=.5*decay(i*.21,1.1)*decay(u,48)*huntWood(n); }
  return v; });

// The brew with taste and the book that knows, 0.38.0.
seed = 2236067977;
const potBelly=band(120,620), potWet=band(500,2600), leafEdge=band(1200,5200), boardKnock=band(160,900);
// The cauldron thinks it over, then lets go: a gulp backwards and a splash.
wav('spit',1.15,t=>{ const n=noise(), u=t-.42; let v=rise(t,.05)*rise(.44-t,.05)*(.45*Math.sin(tau*(95*t+330*t*t*t))*(.6+.4*sine(t,17))+.9*potBelly(n)*Math.max(0,sine(t,13+20*t)));
  if(u>0) v+=rise(u,.003)*(decay(u,26)*2.2*potWet(n)+decay(u,13)*.5*Math.sin(tau*(620*u-760*u*u)));
  for(const x of [.72,.8,.93]) { const w=t-x; if(w>0) v+=decay(w,48)*1.1*potWet(n)+decay(w,55)*.25*Math.sin(tau*(700*w+2100*w*w)); } return v; });
// Heavy boards fall open, old pages settle after them.
wav('tome',.85,t=>{ const a=boardKnock(noise()), b=leafEdge(noise()), u=t-.13;
  return rise(t,.05)*rise(.14-t,.04)*.5*b+(u>0?rise(u,.002)*(decay(u,30)*2.3*a+decay(u,38)*.35*Math.sin(tau*118*u)):0)+(u>.05?rise(u-.05,.04)*decay(u-.05,8)*.75*b*(.55+.45*Math.max(0,sine(u,23-14*u))):0); });

// What the named places answer, 0.39.0.
seed = 3141592653;
const hotFizz=band(1800,6000), boneTap=band(900,3200), lidKnock=band(140,760), noseBlast=band(350,2600), thread=band(700,2400), yolk=band(260,1700);
// A frozen mouthful came back up.
wav('hic',.42,t=>{ const n=noise(); return rise(t,.006)*rise(.16-t,.05)*(.75*Math.sin(tau*(250*t+1500*t*t))+.35*Math.sin(tau*(505*t+3000*t*t)))+(t>.15?rise(t-.15,.004)*decay(t-.15,34)*(.9*potBelly(n)+.3*Math.sin(tau*150*(t-.15))):0); });
// Bare feet meet the coals: a hiss with crackles.
wav('sizzle',1.5,t=>{ const a=hotFizz(noise()); let v=rise(t,.01)*(decay(t,3.1)*.9*a*(.7+.3*sine(t,31)));
  for(const x of [.05,.19,.27,.44,.61,.83,1.02]) { const u=t-x; if(u>=0) v+=decay(u,90)*1.3*boneTap(noise()); } return v; });
// Three knocks on a stone lid, the answer is one from below.
wav('knuckles',1.7,t=>{ const a=lidKnock(noise()); let v=0;
  for(const [x,g,f] of [[0,1,176],[.2,.9,181],[.4,1,174],[1.08,1.2,92]]) { const u=t-x; if(u>=0) v+=g*rise(u,.0015)*(decay(u,24)*1.8*a+decay(u,19)*.55*Math.sin(tau*f*u)); } return v; });
// A web as big as a room, plucked by a falling mage.
wav('boing',1.25,t=>{ const wob=1+.16*decay(t,2.4)*Math.sin(tau*8.5*t); const n=thread(noise());
  return rise(t,.004)*decay(t,3.4)*(.6*Math.sin(tau*(142*t+34*Math.sin(tau*4.2*t)/9))*wob+.34*Math.sin(tau*(287*t+70*Math.sin(tau*4.2*t)/9))+.18*Math.sin(tau*431*t))+decay(t,30)*.8*n; });
// Ribs of a giant: four seconds of rattling, then a dance that limps.
wav('ribs',12,t=>{ let v=0; const n=boneTap(noise());
  for(let i=0;i<12;i++) { const u=t-.25-i*.3; if(u>=0&&u<.2) v+=.45*rise(u,.001)*decay(u,40)*(n+.4*Math.sin(tau*(310+41*(i*5%7))*u)); }
  const tune=[0,3,7,3,8,7,3,-2, 0,3,7,12,10,7,3,5, 0,0,7,3,8,7,3,-2, 7,5,3,2,0,-5,0,0];
  for(let i=0;i<32;i++) { const u=t-4-i*.25-(i%2?.045:0); if(u<0||u>.7) continue; const f=294*2**(tune[i]/12);
    v+=(i%4?.5:.72)*rise(u,.0012)*(decay(u,9)*.62*Math.sin(tau*f*u)+decay(u,15)*.34*Math.sin(tau*f*2.76*u)+decay(u,26)*.2*Math.sin(tau*f*5.4*u)+decay(u,70)*.8*n); }
  return v; });
// An oak with a tickle in a nostril as wide as a door.
wav('sneeze',2.9,t=>{ const n=noise(), a=noseBlast(n), d=lidKnock(n), u=t-1.7; let v=0;
  for(const [x,len,f] of [[0,.55,118],[.72,.8,132]]) { const w=t-x; if(w>=0&&w<len) v+=rise(w,len*.6)*rise(len-w,.09)*(.3*a+.4*Math.sin(tau*(f*w+55*w*w)+1.4*sine(w,37))); }
  if(u>0) v+=rise(u,.006)*(decay(u,5.2)*2.1*a+decay(u,4)*1.7*d+decay(u,6)*.7*Math.sin(tau*(210*u-70*u*u)+2*sine(u,61)))*(u<.75?1:decay(u-.75,9));
  return v; });
// A hen that is not sure.
wav('cluck',.85,t=>{ let v=0; for(const [x,len,f,up] of [[0,.1,520,-900],[.17,.1,560,-900],[.36,.32,500,900]]) { const u=t-x; if(u>=0&&u<len) { const p=tau*(f*u+up*u*u); v+=rise(u,.012)*rise(len-u,.04)*(.5*Math.sin(p)+.35*Math.sin(2*p)+.24*Math.sin(3*p+.4))*(.72+.28*sine(u,44)); } } return v; });
// Teeth meet an egg.
wav('eggshell',1.,t=>{ const a=boneTap(noise()), b=yolk(noise()); let v=rise(t,.001)*decay(t,26)*2.4*a;
  for(const x of [.035,.08,.14,.25,.4]) { const u=t-x; if(u>=0) v+=decay(u,75)*1.5*a; }
  const u=t-.16; if(u>0) v+=rise(u,.03)*decay(u,7)*1.1*b*(.5+.5*Math.max(0,sine(u,12-5*u))); return v; });
// Nine stones breathe in, somebody is gone.
wav('whirl',2.3,t=>{ const k=Math.min(t/1.5,1), a=thread(noise()); const pulse=.5+.5*Math.sin(tau*(3*t+3.6*t*t));
  const u=t-1.5; let v=t<1.5?rise(t,.3)*k*(.3*Math.sin(tau*(164*t+60*t*t))*pulse+.22*Math.sin(tau*(246*t+90*t*t))*pulse+.5*a*k*pulse):0;
  if(u>0) v+=rise(u,.002)*(decay(u,7)*1.1*a+decay(u,9)*.6*Math.sin(tau*(880*u-620*u*u))); return v; });
