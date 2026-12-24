const versao="ceia-site-BUILD_ID";
self.addEventListener("install",event=>event.waitUntil(self.skipWaiting()));
self.addEventListener("activate",event=>event.waitUntil(self.clients.claim()));
self.addEventListener("fetch",event=>{
 const req=event.request;
 if(req.method!=="GET"||!req.url.startsWith(self.registration.scope))return;
 event.respondWith((async()=>{
   const cache=await caches.open(versao);
   const u=new URL(req.url);
   if(u.href.split("?")[0]===self.registration.scope)u.pathname+="index.html";
   const local=await cache.match(u.href,{ignoreSearch:true});
   if(local && (!self.navigator.onLine || u.search==="?v=BUILD_ID" || u.pathname.includes("/audio/")))return local;
   try{
     const r=await fetch(req);
     return !r.ok && local ? local : r;
   }catch(err){
     if(local)return local;
     if(u.pathname.endsWith("/appsettings.Production.json"))return new Response("{}",{headers:{"Content-Type":"application/json"}});
     throw err;
   }
 })());
});
