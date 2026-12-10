const fs=require('fs'), path=require('path'), zlib=require('zlib');
const ROOT=path.join(__dirname,'..'), M=path.join(ROOT,'Media'), P=path.join(ROOT,'preview');
fs.mkdirSync(M,{recursive:true});fs.mkdirSync(P,{recursive:true});
const clamp=(x,a=0,b=1)=>Math.max(a,Math.min(b,x)), mix=(a,b,t)=>a.map((v,i)=>v+(b[i]-v)*clamp(t)), rgb=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)), S=(a,b,x)=>{let t=clamp((x-a)/(b-a));return t*t*(3-2*t)}, TAU=Math.PI*2;
const brass=rgb('#a77c43'), gleam=rgb('#efcf8c'), dark=rgb('#292018'), black=rgb('#110f0d'), gold=rgb('#d8ba7a'), ivory=rgb('#f2dfb6');
const hash=(x,y)=>{let n=Math.sin(x*127.1+y*311.7)*43758.5453;return n-Math.floor(n)};
const gr=(x,y)=> (hash(Math.floor(x*410),Math.floor(y*410))-.5)*8 + Math.sin(x*95+y*64)*1.3;
const mod=(c,d)=>c.map(v=>clamp(v+d,0,255));
function metal(x,y,t){return mod(mix(mix(brass,gleam,.55+.25*Math.sin(t*TAU)),dark,.12+.17*y),gr(x,y))}
function blend(a,b,alpha=1){let A=clamp((b[3]??255)/255*alpha), D=(a[3]??255)/255, O=A+D*(1-A);return O?[...a.slice(0,3).map((v,i)=>(b[i]*A+v*D*(1-A))/O),O*255]:[0,0,0,0]}
const rgba=(c,a=255)=>[...c,a], trans=[0,0,0,0];
const sdSeg=(x,y,ax,ay,bx,by)=>{let dx=bx-ax,dy=by-ay,t=clamp(((x-ax)*dx+(y-ay)*dy)/(dx*dx+dy*dy||1));return Math.hypot(x-ax-dx*t,y-ay-dy*t)};
const box=(x,y,cx,cy,hw,hh,r)=>{let dx=Math.abs(x-cx)-hw+r,dy=Math.abs(y-cy)-hh+r;return Math.hypot(Math.max(dx,0),Math.max(dy,0))+Math.min(Math.max(dx,dy),0)-r};
function poly(x,y,p){let on=false;for(let i=0,j=p.length-1;i<p.length;j=i++){let [a,b]=p[i],[c,d]=p[j];if((b>y)!=(d>y)&&x<(c-a)*(y-b)/(d-b)+a)on=!on;}return on}
function render(w,h,f){let out=Buffer.alloc(w*h*4),s=3;for(let j=0;j<h;j++)for(let i=0;i<w;i++){let p=[0,0,0,0];for(let b=0;b<s;b++)for(let a=0;a<s;a++){let q=f((i+(a+.5)/s)/w,(j+(b+.5)/s)/h);let alpha=q[3]/255;p[0]+=q[0]*alpha;p[1]+=q[1]*alpha;p[2]+=q[2]*alpha;p[3]+=q[3];}let k=(j*w+i)*4,A=p[3]/255;for(let z=0;z<3;z++)out[k+z]=A?Math.round(p[z]/A):0;out[k+3]=Math.round(p[3]/(s*s));}return out}
const crc32=b=>{let c=0xffffffff;for(let v of b){c^=v;for(let j=0;j<8;j++)c=(c>>>1)^((c&1)?0xedb88320:0)}return(c^0xffffffff)>>>0};
function chunk(n,b){let t=Buffer.from(n),o=Buffer.alloc(12+b.length);o.writeUInt32BE(b.length);t.copy(o,4);b.copy(o,8);o.writeUInt32BE(crc32(Buffer.concat([t,b])),8+b.length);return o}
function png(w,h,b){let hd=Buffer.alloc(13);hd.writeUInt32BE(w);hd.writeUInt32BE(h,4);hd[8]=8;hd[9]=6;let raw=Buffer.alloc((w*4+1)*h);for(let y=0;y<h;y++)b.copy(raw,y*(w*4+1)+1,y*w*4,(y+1)*w*4);return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',hd),chunk('IDAT',zlib.deflateSync(raw)),chunk('IEND',Buffer.alloc(0))])}
function save(n,w,h,f){let b=render(w,h,f),t=Buffer.alloc(18+b.length);t[2]=2;t.writeUInt16LE(w,12);t.writeUInt16LE(h,14);t[16]=32;t[17]=8;for(let y=0;y<h;y++)for(let x=0;x<w;x++){let i=((h-y-1)*w+x)*4,j=18+(y*w+x)*4;t[j]=b[i+2];t[j+1]=b[i+1];t[j+2]=b[i];t[j+3]=b[i+3]}fs.writeFileSync(path.join(M,n+'.tga'),t);fs.writeFileSync(path.join(P,n+'.png'),png(w,h,b));}
function leather(x,y){let v=hash(Math.floor(x*83),Math.floor(y*103)), veins=Math.sin(x*53+y*37)*Math.sin(x*39-y*67);return mod(mix(rgb('#332a21'),rgb('#191a18'),S(0,1,y)),(v-.5)*6+veins*2);}
function band(x,y){let c=leather(x,y);if(y<.075)c=mix(brass,gleam,.36);else if(y<.12)c=rgb('#4a3421');else if(y>.945)c=rgb('#59442b');else if(y>.89)c=rgb('#120f0c');else if(y<.17)c=mod(c,13); if((y>.18&&y<.2)||(y>.82&&y<.84))c=mix(c,brass,.35);return c}
save('ribbon_body',128,64,(x,y)=>rgba(band(x,y)));
save('ribbon_tail',32,64,(x,y)=>{let edge=.60*(1-Math.abs(2*y-1));if(x<edge)return trans;let c=band(x,y);if(x-edge<.12)c=metal(x,y,y);if(x-edge<.045)c=rgb('#513a24');return rgba(c)});
save('medallion_ring',128,128,(x,y)=>{let X=x-.5,Y=y-.5,r=Math.hypot(X,Y),a=Math.atan2(Y,X),t=(a+Math.PI)/TAU;let c=trans;
 if(r>.294&&r<.458){if(r>.446)c=rgba(black);else if(r>.424)c=rgba(metal(x,y,t));else if(r>.410)c=rgba(dark);else if(r>.345)c=rgba(metal(x,y,t));else if(r>.332)c=rgba(rgb('#9b6b37'));else if(r>.315)c=rgba(rgb('#e5b978'));else c=rgba(black);if(r>.35&&r<.405){let tick=Math.abs(Math.sin(a*16));if(tick<.12)c=rgba(rgb('#594323'));}}
 const dist=Math.min(Math.abs(X),Math.abs(Y)),along=Math.max(Math.abs(X),Math.abs(Y));
 if(along>.397&&along<.49&&dist<.055*(1-Math.abs(along-.438)/.052))c=rgba(dist<.012?gleam:metal(x,y,t));
 return c});
save('medallion_emblem',128,128,(x,y)=>{let r=Math.hypot(x-.5,y-.5);if(r>.495)return trans;let c=rgba(mod(mix(rgb('#38354b'),rgb('#735337'),S(.18,.92,y)),gr(x,y)*.45-25*r));if(r>.464)c=rgba(rgb('#332820'));else if(r>.448)c=rgba(brass);
 // Two opposing engraved speech shields, with a bright forward voice. Silhouette reads at 24px.
 function bubble(cx,cy,tail,base){let d=box(x,y,cx,cy,.25,.145,.12);let p=tail<0?[[cx-.18,cy+.075],[cx-.21,cy+.24],[cx+.01,cy+.12]]:[[cx+.18,cy+.075],[cx+.21,cy+.24],[cx-.01,cy+.12]];
 if(d<.025||poly(x,y,p))c=rgba(rgb('#1b1715'));if(d<0||poly(x,y,p)){let col=mix(base,gleam,.35*(1-y));if(d>-.022)col=mix(col,dark,.24);c=rgba(col);if(d<-.025&&Math.abs(y-cy)<.013&&Math.abs(x-cx)<.13)c=rgba(mix(base,dark,.42));}}
 bubble(.40,.39,-1,rgb('#ad7e43'));bubble(.60,.54,1,ivory);return c});
save('compass',256,256,(x,y)=>{let X=x-.5,Y=y-.5,r=Math.hypot(X,Y),a=Math.atan2(Y,X);let c=trans;
 if(r<.47)c=rgba(mix(rgb('#211d18'),rgb('#2c271f'),1-r/.47),160);
 if(Math.abs(r-.45)<.008)c=rgba(brass,205);else if(Math.abs(r-.417)<.004)c=rgba(brass,120);else if(Math.abs(r-.235)<.005)c=rgba(brass,120);
 let tick=Math.abs(Math.sin(a*12));if(r>.419&&r<.445&&tick<.14)c=rgba(gold,160);
 for(let i=0;i<8;i++){let theta=i*Math.PI/4,co=Math.cos(theta),si=Math.sin(theta),u=X*co+Y*si,v=-X*si+Y*co;let L=i%2===0?.37:.305;if(u>.04&&u<L&&Math.abs(v)<.030*(1-u/L))c=rgba(v<0?rgb('#a48552'):rgb('#624c31'),115)}
 if(r<.085)c=rgba(rgb('#282218'),240);if(Math.abs(r-.083)<.007)c=rgba(brass,180);return c});
save('leather',128,128,(x,y)=>{let c=leather(x,y);return rgba(mod(c,13*(1-Math.hypot(x-.5,y-.5))))});
save('button_surface',64,64,(x,y)=>{let g= Math.round(215+25*Math.cos(Math.PI*y)+gr(x,y)*.4);if(y<.055)g=255;if(y>.94)g=148;return [g,g,g,255]});
save('corner',64,64,(x,y)=>{let c=trans;
 const d=Math.min(sdSeg(x,y,.08,.8,.08,.19),sdSeg(x,y,.08,.19,.19,.08),sdSeg(x,y,.19,.08,.8,.08));if(d<.057)c=rgba(d<.022?gleam:brass);
 const d2=Math.min(sdSeg(x,y,.21,.53,.21,.24),sdSeg(x,y,.21,.24,.53,.21));if(d2<.024)c=rgba(brass,210);
 if(Math.abs(x-.16)+Math.abs(y-.16)<.105)c=rgba(gleam);if(Math.hypot(x-.16,y-.16)<.038)c=rgba(dark);return c});
save('divider',128,16,(x,y)=>{let c=trans, fade=Math.sin(Math.PI*x);if(Math.abs(y-.5)<.065)c=rgba(brass,255*fade);if(Math.abs(x-.5)*12+Math.abs(y-.5)<.43)c=rgba(gold);return c});
console.log('Generated 9 TGA + PNG previews');
