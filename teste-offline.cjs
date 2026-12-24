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

// O celular deve aceitar novos comandos da TV, inclusive no último slide.
{
 const html=fs.readFileSync("wwwroot/controle.html","utf8");
 const elementos=new Map([...html.matchAll(/id="([^"]+)"/g)].map(m=>[m[1],{}]));
 const acoes=elementos.get("acoes"),botoes=[];
 acoes.replaceChildren=()=>botoes.length=0;
 acoes.appendChild=b=>botoes.push(b);
 const doc={getElementById:id=>elementos.get(id),addEventListener(){},
   createElement:()=>({dataset:{}}),querySelectorAll:()=>botoes};
 const controle={document:doc,setInterval(){}};
 vm.runInNewContext(fs.readFileSync("wwwroot/controle.js","utf8"),controle);
 for(const comandos of [{memorias:"Memórias",fechar:"Fechar",creditos:"Créditos"},
    {automatico:"Pausar",memorias:"Avançar",fechar:"Fechar"},{voltar:"Voltar",fechar:"Fechar"}]){
    controle.mostrar({estado:{comandos},online:true});
    assert.deepEqual(botoes.filter(b=>!b.disabled).map(b=>b.dataset.cmd).sort(),Object.keys(comandos).sort());
 }
 let click,entradas=0;
 env.document.addEventListener=(tipo,fn)=>{if(tipo==="click")click=fn};
 env.document.documentElement={requestFullscreen(){entradas++;return Promise.resolve()}};
 vm.runInNewContext(fs.readFileSync("wwwroot/noite.js","utf8"),env);
 const ev={isTrusted:true,target:{closest:s=>s==="button[data-palco]"}};
 click(ev);env.document.fullscreenElement={};click(ev);
 assert.equal(entradas,1);
 console.log("OK controle nos créditos e nas memórias, tela cheia simulada");
}
