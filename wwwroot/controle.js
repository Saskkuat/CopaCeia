"use strict";
const el=id=>document.getElementById(id);
let config,chave="",estado={},ultimo="",timer,ocupado=false,versao=0;
let lock;
async function acordar(){
 if(!chave||document.hidden)return;
 if(!lock||lock.released)try{lock=await navigator.wakeLock.request("screen")}catch{}
}
document.addEventListener("visibilitychange",acordar);
function relogio(){
 const t=Math.max(0,Math.floor((Date.now()-estado.inicio)/1000));
 el("cronometro").textContent=estado.inicio?"Tempo total · "+[Math.floor(t/3600),Math.floor(t/60)%60,t%60].map(v=>String(v).padStart(2,"0")).join(":"):"";
}
setInterval(relogio,1000);
function aviso(v){el("estado").textContent=v}
async function rpc(acao,credencial,dados){
 const ctrl=new AbortController(),t=setTimeout(()=>ctrl.abort(),8000);
 try{
  if(!config)config=await (await fetch("appsettings.json",{signal:ctrl.signal,cache:"no-store"})).json();
  const r=await fetch(config.Url.replace(/\/$/,"")+"/rest/v1/rpc/palco_ceia",{
    method:"POST",headers:{apikey:config.Key,"Content-Type":"application/json"},
    body:JSON.stringify({acao,chave:credencial,dados}),signal:ctrl.signal});
  if(!r.ok)throw new Error(String(r.status));
  return await r.json();
 }finally{clearTimeout(t)}
}
function mostrar(r){
 estado=r.estado||{};
 const ativo=r.online && !r.pendente;
 aviso(r.rejeitado?"A tela mudou. Confira a próxima ação.":!r.online?"Aguardando notebook…":r.pendente?"Comando enviado…":"● TV conectada");
 el("selo").textContent=[estado.selo,estado.indice?estado.indice+" / "+estado.total:""].filter(Boolean).join(" · ");
 el("titulo").textContent=estado.titulo||"Conectando…";
 el("info").textContent=estado.tempo!=null?"Discurso · "+estado.tempo+" s":estado.comandos?.play?"Volume · "+estado.volume+"%":"";
 relogio();
 el("proxima").textContent=estado.proxima?"A seguir · "+estado.proxima:"";
 const comandos=estado.comandos||{};
 const id=JSON.stringify(comandos);
 if(ultimo!==id){
  ultimo=id;el("acoes").replaceChildren();
  const ordem=["oficial","ensaio","abrir","automatico","memorias","fechar","avancar","revelar","pular","discurso","fim","aplaudir","voltar","intervalo","emergencia","aplausos","risadas","suspense","grilos","creditos","repetir","play","pausa","stop","menos","mais","silencio"];
  const prioridade=k=>k==="sair"?999:ordem.includes(k)?ordem.indexOf(k):ordem.length;
  el("formato").hidden=!("podio" in comandos || "rapido" in comandos);
  for(const cmd of Object.keys(comandos).filter(k=>k!=="podio" && k!=="rapido").sort((a,b)=>prioridade(a)-prioridade(b))){
   const titulo=comandos[cmd];
   if(!titulo)continue;
   const b=document.createElement("button");
   b.type="button";b.dataset.cmd=cmd;b.textContent=titulo;el("acoes").appendChild(b);
  }
 }
 for(const b of document.querySelectorAll("[data-cmd]")){
  const cmd=b.dataset.cmd;
  b.disabled=!(ativo || (r.online && cmd==="emergencia"))||!comandos[cmd];
  if(cmd==="podio"||cmd==="rapido")b.setAttribute("aria-pressed",String(cmd===(estado.rapido?"rapido":"podio")));
 }
}
function sair(){
 lock?.release();lock=null;
 versao++;clearTimeout(timer);chave="";estado={};ultimo="";ocupado=false;
 el("par").hidden=false;el("controle").hidden=true;el("mestre").value="";
}
async function atualizar(cmd){
 const atual=versao;
 clearTimeout(timer);
 if(!chave)return;
 if(cmd){
  if(ocupado)return;
  ocupado=true;
  document.querySelectorAll("[data-cmd]").forEach(b=>b.disabled=true);
  aviso("Enviando…");
 }
 try{
  const r=await rpc(cmd?"enviar":"ler",chave,{comando:cmd,passo:estado.passo});
  if(atual!==versao)return;
  mostrar(r);
 }catch(err){
  if(atual!==versao)return;
  if(err.message==="400"){sair();aviso("Sessão encerrada. Conecte novamente.");return}
  document.querySelectorAll("[data-cmd]").forEach(b=>b.disabled=true);
  aviso("Sem confirmação. Reconectando…");
 }finally{
  if(atual===versao){ocupado=false;timer=setTimeout(()=>atualizar(),cmd?350:950)}
 }
}
el("controle").onclick=ev=>{
 const cmd=ev.target.dataset.cmd;
 if(!cmd||ocupado||!estado.comandos?.[cmd])return;
 if(cmd==="fechar"&&!confirm("Fechar as cortinas e exibir a despedida?"))return;
 if(cmd==="sair"&&!confirm("Voltar ao painel administrativo na TV?"))return;
 versao++;atualizar(cmd);
};
el("par").onsubmit=async ev=>{
 ev.preventDefault();el("conectar").disabled=true;
 try{
  const r=await rpc("parear",el("mestre").value.trim(),{codigo:el("codigo").value.toUpperCase()});
  chave=r.chave;acordar();el("mestre").value="";el("par").hidden=true;el("controle").hidden=false;
  await atualizar();
 }catch{aviso("Confira o código, o token mestre e a conexão da TV.")}
 finally{el("conectar").disabled=false}
};
el("sair").onclick=()=>{sair();aviso("Celular desconectado.")};
