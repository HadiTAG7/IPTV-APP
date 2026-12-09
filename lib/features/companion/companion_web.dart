/// Self-contained: no CDN, analytics, cookies or third-party requests. The QR
/// token is in the fragment and is removed from history before any API call.
const companionWebHtml = r'''<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>IPTV Remote</title><style>
:root{color-scheme:dark;font:17px system-ui;background:#10151d;color:#f4f6fa}body{max-width:650px;margin:auto;padding:20px}button,select,input{font:inherit;padding:12px;border-radius:12px;border:1px solid #536075;background:#202b3b;color:inherit;min-height:48px}button{cursor:pointer}button:focus-visible,input:focus-visible,select:focus-visible{outline:3px solid #69c9ff}button:disabled{opacity:.45}select,input{width:100%;box-sizing:border-box;margin:6px 0}.row{display:flex;gap:8px;margin:10px 0;flex-wrap:wrap}.row>*{flex:1}#items button{display:block;width:100%;text-align:start;margin:8px 0}small{color:#c0cad8}#status{min-height:25px}h1{font-size:26px}
</style><body><div class="row"><h1 id="heading"></h1><button id="language">العربية</button></div>
<small id="notice"></small><p id="status" role="status" aria-live="polite"></p><p id="playing"></p>
<div class="row"><button data-control="previous">CH −</button><button data-control="toggle" id="toggle"></button><button data-control="next">CH +</button></div>
<div class="row"><button data-control="seekBack">−10s</button><button data-control="stop" id="stop"></button><button data-control="seekForward">+10s</button></div>
<div class="row"><button data-control="volumeDown">🔉 −</button><button data-control="volumeUp">🔊 +</button></div>
<label id="sourceLabel" for="source"></label><select id="source"></select><label id="listLabel" for="list"></label><select id="list"></select>
<div class="row"><button id="moveUp"></button><button id="moveDown"></button></div>
<form id="search"><label id="searchLabel" for="query"></label><div class="row"><input id="query" maxlength="100"><button id="searchButton"></button></div></form>
<div id="items"></div><div class="row"><button id="previous"></button><button id="next"></button></div>
<script>
'use strict';
let token=location.hash.slice(1)||sessionStorage.getItem('iptv-companion')||'';
if(/^[A-Za-z0-9_-]{43}$/.test(token))sessionStorage.setItem('iptv-companion',token);
history.replaceState(null,'',location.pathname);
let ar=navigator.language.startsWith('ar'),offset=0,busy=false,more=false,listOrder=[];
const el=id=>document.getElementById(id), words={en:{heading:'Phone remote',notice:'Same Wi-Fi only. Keep the app open. Pairing expires after two hours. Use a trusted network; local HTTP is not encrypted.',toggle:'Play / pause',stop:'Stop',sourceLabel:'Subscription',listLabel:'Channel list',searchLabel:'Search channels',searchButton:'Search',previous:'Previous',next:'Next',all:'All channels',fav:'Favorites',recent:'Recent',ready:'Connected',error:'Unavailable or pairing expired. Check the app and pair again.',empty:'No channels',playing:'Now playing: '},ar:{heading:'ريموت الجوال',notice:'على شبكة واي فاي نفسها فقط. اترك التطبيق مفتوحًا. ينتهي الاقتران بعد ساعتين. استخدم شبكة موثوقة؛ الاتصال المحلي HTTP غير مشفر.',toggle:'تشغيل / إيقاف مؤقت',stop:'إيقاف',sourceLabel:'الاشتراك',listLabel:'قائمة القنوات',searchLabel:'البحث عن قناة',searchButton:'بحث',previous:'السابق',next:'التالي',all:'كل القنوات',fav:'المفضلة',recent:'الأخيرة',ready:'متصل',error:'تعذر الاتصال أو انتهى الاقتران. تحقق من التطبيق وأعد الاقتران.',empty:'لا توجد قنوات',playing:'يُعرض الآن: '}};
const t=k=>words[ar?'ar':'en'][k]||k;
Object.assign(words.en,{moveUp:'Move list up ↑',moveDown:'Move list down ↓',staleOrder:'List order changed. Refresh the list and try again.'});
Object.assign(words.ar,{moveUp:'نقل القائمة لأعلى ↑',moveDown:'نقل القائمة لأسفل ↓',staleOrder:'تغير ترتيب القوائم. حدّث القائمة وأعد المحاولة.'});
function translate(){document.documentElement.lang=ar?'ar':'en';document.documentElement.dir=ar?'rtl':'ltr';for(const id of ['heading','notice','toggle','stop','sourceLabel','listLabel','searchLabel','searchButton','previous','next','moveUp','moveDown'])el(id).textContent=t(id);el('language').textContent=ar?'English':'العربية';}
async function api(data){if(!/^[A-Za-z0-9_-]{43}$/.test(token))throw Error();const response=await fetch('/remote',{method:'POST',headers:{'Content-Type':'application/json',Authorization:'Bearer '+token},body:JSON.stringify(data),signal:AbortSignal.timeout(12000)});const body=await response.json();if(!response.ok||body.error)throw Error(body.error||'unavailable');return body;}
async function run(action){if(busy)return;busy=true;try{await action();el('status').textContent=t('ready');}catch(error){el('status').textContent=t(error.message==='staleOrder'?'staleOrder':'error');}finally{busy=false;}}
function options(target,rows){target.replaceChildren();for(const row of rows){const o=document.createElement('option');o.value=row.id;o.textContent=row.label||t(row.id);target.append(o);}}
function setLists(rows,selected){options(el('list'),rows);listOrder=rows.filter(r=>r.id.startsWith('list:')).map(r=>Number(r.id.slice(5)));if(selected)el('list').value=selected;moveButtons();}
function moveButtons(){const index=listOrder.indexOf(Number(el('list').value.slice(5)));el('moveUp').disabled=index<=0;el('moveDown').disabled=index<0||index>=listOrder.length-1;}
async function lists(){const data=await api({action:'lists',source:Number(el('source').value)});setLists(data.lists);offset=0;await channels();}
async function moveList(direction){const selected=el('list').value;try{const data=await api({action:'moveList',source:Number(el('source').value),listId:Number(selected.slice(5)),direction,expected:listOrder});setLists(data.lists,selected);}catch(error){await lists();throw error;}}
async function channels(){const data=await api({action:'channels',source:Number(el('source').value),list:el('list').value,query:el('query').value,offset});el('items').replaceChildren();for(const row of data.channels){const b=document.createElement('button');b.textContent=row.name;b.onclick=()=>run(async()=>{await api({action:'tune',handle:row.handle});await state();});el('items').append(b);}if(!data.channels.length)el('items').textContent=t('empty');more=data.more;el('previous').disabled=offset===0;el('next').disabled=!more;}
async function state(){const data=await api({action:'state'});el('playing').textContent=data.title?t('playing')+data.title:'';for(const b of document.querySelectorAll('[data-control]'))b.disabled=!data.active;}
el('language').onclick=()=>{ar=!ar;translate();run(lists);};
el('source').onchange=()=>run(lists);el('list').onchange=()=>run(async()=>{moveButtons();offset=0;await channels();});
el('moveUp').onclick=()=>run(()=>moveList(-1));el('moveDown').onclick=()=>run(()=>moveList(1));
el('search').onsubmit=e=>{e.preventDefault();run(async()=>{offset=0;await channels();});};
el('previous').onclick=()=>run(async()=>{offset=Math.max(0,offset-50);await channels();});
el('next').onclick=()=>run(async()=>{offset+=50;await channels();});
for(const b of document.querySelectorAll('[data-control]'))b.onclick=()=>run(async()=>{await api({action:'control',control:b.dataset.control});await state();});
translate();run(async()=>{options(el('source'),(await api({action:'sources'})).sources);if(el('source').value)await lists();await state();});
setInterval(()=>{if(!document.hidden)run(state);},5000);
</script></body></html>''';
