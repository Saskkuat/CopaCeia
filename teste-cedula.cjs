const vm=require("node:vm"),fs=require("node:fs"),assert=require("node:assert/strict");
const nodes={},memoria=new Map(),votos={"Modo Avião":"Bia"},origens={};
const pijama="Capa de Revista - Melhor Pijama";
let falha=false,aberto=true;
function node(){
 return {children:[],value:"",appendChild(x){this.children.push(x)},add(x){this.children.push(x)},setAttribute(){},remove(){}};
}
function navegador(store=memoria){
 for(const [,id] of fs.readFileSync("wwwroot/leve.html","utf8").matchAll(/id="([^"]+)"/g))nodes[id]=node();
 const env={URLSearchParams,console,Date,TextEncoder,crypto:require("node:crypto").webcrypto,setTimeout,clearTimeout,setInterval(){},AbortController,
 localStorage:{getItem:k=>store.get(k),setItem:(k,v)=>store.set(k,v)},
 Option:class{constructor(n){this.n=n}remove(){}},history:{replaceState(){}},location:{hash:"",pathname:"/",search:""},
 document:{getElementById:id=>nodes[id],createElement:node},fetch:async(url,opts)=>{
 if(url==="appsettings.json")return {ok:true,json:async()=>({Url:"https://example.com",Key:"mock"})};
 const b=JSON.parse(opts.body);
 if(falha)throw Error();
 const resposta=data=>({ok:true,headers:{get(){return null}},json:async()=>data});
 if(url.endsWith("prazo_ceia"))return resposta({aberto});
 assert(url.endsWith("cedula_ceia"));assert.equal(b.token,"abc");assert.match(b.dispositivo,/^[a-f0-9]{64}$/);
 if(b.categoria){
  assert.equal(b.escolha,undefined);
  if(b.candidato)votos[b.categoria]=b.candidato;else delete votos[b.categoria];
  origens[b.categoria]=b.dispositivo;
  return resposta({ok:true});
 }
 return resposta({aberto,fim:new Date(Date.now()+600000).toISOString(),categorias:[pijama,"Modo Avião"],nomes:["Clara","Bia"],
   registradas:Object.keys(votos),votos:Object.fromEntries(Object.entries(votos).filter(([k])=>origens[k]===b.dispositivo))});
 }};
 env.window=env;
 const run=s=>vm.runInNewContext(s,env);
 for(const f of ["cedula","leve"])run(fs.readFileSync("wwwroot/"+f+".js","utf8"));
 return run;
}
(async()=>{
 let run=navegador();
 const abrir=()=>run("token='abc';consultar('entrar')");
 const campo=cat=>run("campos").get(cat);
 const votar=async n=>{const c=campo(pijama);c.value=n;await c.onchange()};
 await abrir();
 assert.equal(campo("Modo Avião").value,"__anterior");assert.equal(campo(pijama).value,"");
 await votar("Clara");assert.equal(votos[pijama],"Clara");
 assert.equal(votos["Modo Avião"],"Bia");
 run=navegador();await abrir();assert.equal(campo(pijama).value,"Clara");
 falha=true;await votar("Bia");assert.equal(run("falhas.size"),1);assert.equal(votos[pijama],"Clara");
 falha=false;await votar("Bia");assert.equal(run("falhas.size"),0);assert.equal(votos[pijama],"Bia");
 run=navegador(new Map());await abrir();assert.equal(campo(pijama).value,"__anterior");
 await votar("");assert.deepEqual(votos,{"Modo Avião":"Bia"});
 aberto=false;await run("consultar('prazo')");assert(nodes.cedula.hidden);
 console.log("OK voto opcional, alteração isolada, retorno, falha, sigilo e encerramento");
})().catch(e=>{console.error(e);process.exitCode=1});
