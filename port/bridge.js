// PiStation Linux adapter for the AGPL upstream renderer.
// No native API is exposed to external websites.
(() => {
 const events=new Map();
 const emit=(name,data)=>{for(const f of events.get(name)||[])try{f(data)}catch(e){console.error(e)}};
 async function rpc(method,...args){
  const r=await fetch('/api',{method:'POST',headers:{'Content-Type':'application/json','X-PiStation-Token':window.PI_TOKEN},body:JSON.stringify({method,args})});
  const j=await r.json();if(!r.ok)throw Error(j.error||'Linux API error');return j.result;
 }
 window.appUrl=(url)=>typeof url==='string'&&url.startsWith('app://')?'/'+url.slice(6):url;
 window.appFallbackUrl=()=>null;
 const api={
  getState:()=>rpc('getState'),getInfo:()=>rpc('getInfo'),
  setSettings:async p=>{const s=await rpc('setSettings',p);emit('settings:changed',s);return s},
  on:(name,fn)=>{if(!events.has(name))events.set(name,new Set());events.get(name).add(fn);return()=>events.get(name).delete(fn)},
  launch:async id=>{const r=await rpc('launch',id);setTimeout(()=>emit('game:started',{id}),250);return r},
  updateGame:async(id,p)=>{const g=await rpc('updateGame',id,p);emit('library:changed',(await rpc('getState')).games);return g},
  power:(a)=>rpc('power',a),
  windowAction:async a=>{if(a==='close')window.close();else if(a==='toggleFullscreen'&&document.fullscreenEnabled){if(document.fullscreenElement)await document.exitFullscreen();else await document.documentElement.requestFullscreen()}},
  soundPacks:async()=>[],dualsenseInfo:async()=>[],gamesRunning:async()=>[],
  downloadsState:async()=>({items:[]}),captureLast:async()=>null,
  passthroughStatus:async()=>({enabled:false}),
  discordState:async()=>({connected:false}),steamFriends:async()=>({connected:false,friends:[]}),
  mediaPlaying:async()=>false,padFallback:async()=>false,
  pathForFile:()=>null
 };
 const emptyLists=new Set(['bluetoothDevices','audioDevices','monitors','captureList','captureEncoders','listFiles','soundPackList','discordGuilds','discordVoiceChannels','discordDirectChats','themeCandidates','sgdbSearch','sgdbList']);
 const logged=new Set();
 window.api=new Proxy(api,{get(obj,key){
  if(key in obj)return obj[key];
  if(typeof key!=='string'||key==='then')return undefined;
  return async()=>{if(!logged.has(key)){console.warn('Linux preview: unsupported',key);logged.add(key)}return emptyLists.has(key)?[]:null};
 }});
})();
