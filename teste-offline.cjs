const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict");
const registros=new Map();
const cache={
 addAll:async requests=>assert(requests.some(r=>r.url.endsWith("/index.html"))),
 put:(k,r)=>registros.set(k,r),match:k=>registros.get(k)?.clone()
};
const base="https://localhost/CopaCeia/";
const env={window:{},TextEncoder,TextDecoder,crypto:require("node:crypto").webcrypto,Request,Response,Blob,URL,
 document:{currentScript:{src:base+"noite.js?v=test"},baseURI:base,addEventListener(){}},
 navigator:{serviceWorker:{register:async()=>{},ready:Promise.resolve()}},
 caches:{open:async()=>cache,keys:async()=>[],delete:async()=>registros.clear()},
 fetch:async()=>new Response("index.html\n_framework/app.wasm\n"),
 localStorage:{getItem:k=>registros.get(k),setItem:(k,v)=>registros.set(k,v)}};
vm.runInNewContext(fs.readFileSync("wwwroot/noite.js","utf8"),env);
(async()=>{
 const n=env.window.noite;
 const d={admin:true,aberto:false,show:true,ano:2026,album:[{legenda:"Festa"}]};
 await assert.rejects(n.salvar("teste",{...d,aberto:true}));
 await n.salvar("teste",d);
 assert(!(await registros.get("edicao").clone().text()).includes("Festa"));
 await assert.rejects(n.ler("outra"));
 assert.equal((await n.ler("teste")).album[0].legenda,"Festa");
 n.marcar(2026,{cena:4});assert.equal(n.ponto(2026).cena,4);
 await n.apagar();await assert.rejects(n.ler("teste"));
 const eventos={};
 const sw={URL,Response,self:{registration:{scope:base},navigator:{onLine:false},addEventListener:(t,f)=>eventos[t]=f},
 caches:{open:async()=>({match:async url=>url===base+"index.html"?new Response("Copa"):null})},
 fetch:async()=>{throw Error("Offline")}};
 vm.runInNewContext(fs.readFileSync("wwwroot/offline.js","utf8"),sw);
 async function abrir(path){
   let result;
   eventos.fetch({request:new Request(base+path),respondWith:p=>result=p});
   return (await result).text();
 }
 assert.equal(await abrir(""),"Copa");
 assert.equal(await abrir("appsettings.Production.json"),"{}");
 console.log("OK cópia offline, prazo, token, cena e exclusão");
})().catch(e=>{console.error(e);process.exitCode=1});
