"use strict";
const guia=[
 [
  "Tô Chegando",
  "Quem sempre chega atrasado."
 ],
 [
  "Modo Avião",
  "Quem é mais desligado."
 ],
 [
  "Wi-Fi da Ceia",
  "Quem fica mais grudado no celular."
 ],
 [
  "Rei / Rainha dos Cacarecos",
  "Quem mais comprou tranqueira online no ano."
 ],
 [
  "Prato de Ouro",
  "Quem mais come"
 ],
 [
  "Desastre Natural",
  "Quem é mais desastrado."
 ],
 [
  "Detetive da Família",
  "Quem descobre tudo primeiro, antes de todo mundo, e sabe de todas as fofocas."
 ],
 [
  "Papagaio de Ouro",
  "Quem mais fala e não deixa ninguém falar."
 ],
 [
  "Capa de Revista - Melhor Pijama",
  "Melhor pijama da ceia."
 ],
 [
  "Melhor Risada",
  "Quem fez todo mundo rir mais no ano."
 ]
];
const el=id=>document.getElementById(id);
let token=new URLSearchParams(location.hash.slice(1)).get("voto")||"";
if(token)history.replaceState(null,"",location.pathname+location.search);
let config,evento,ajuste=0,aguardando=false,proxima=0;
let dispositivo;
const registradas=new Set(),gravando=new Set(),falhas=new Set();
const campos=new Map();
function texto(tag,value,container){
  const node=document.createElement(tag);
  node.textContent=value;
  container.appendChild(node);
  return node;
}
function progresso(){
  const total=campos.size;
  const feitas=registradas.size;
  el("contagem").textContent=feitas+" de "+total+" registradas";
  el("barra").max=total;el("barra").value=feitas;
  el("sair").disabled=gravando.size>0;
  el("pendentes").textContent=gravando.size?"Salvando… aguarde antes de sair.":falhas.size?"Há escolhas sem confirmação. Confira as categorias indicadas.":"Você pode voltar pelo mesmo link até o encerramento.";
}
function relogio(){
  if(!evento || !evento.aberto)return;
  const s=Math.max(0,Math.ceil((Date.parse(evento.fim)-Date.now()-ajuste)/1000));
  const dois=n=>String(n).padStart(2,"0");
  el("tempo").textContent=(s>=86400?Math.floor(s/86400)+"d ":"")+[Math.floor(s/3600)%24,Math.floor(s/60)%60,s%60].map(dois).join(":");
  if(!aguardando && Date.now()>=proxima)consultar("prazo");
}
function categorias(d){
  const ordem=guia.filter(g=>d.categorias.includes(g[0]));
  for(const nome of d.categorias)if(!ordem.some(g=>g[0]===nome))ordem.push([nome,""]);
  return ordem;
}
function galeria(label,select,nomes,fotos){
  const abrir=texto("button","Ver candidatos com foto",label);
  select.abrir=abrir;abrir.className="ver-foto";abrir.type="button";
  abrir.onclick=()=>{
    const caixa=document.createElement("div");
    caixa.className="seletor";caixa.setAttribute("role","dialog");
    const sec=texto("section","",caixa);
    const voltar=texto("button","Voltar à cédula",sec);voltar.type="button";
    voltar.className="light";
    voltar.onclick=()=>{caixa.remove();abrir.focus();};
    const lista=texto("div","",sec);lista.className="opcoes-fotos";
    for(const n of nomes){
      const b=texto("button","",lista);b.type="button";
      if(fotos[n]){
        const img=texto("img","",b);img.src=fotos[n];img.alt="";
      }else texto("span",n[0],b);
      b.append(n);
      b.onclick=()=>{select.value=n;select.onchange();voltar.onclick();};
    }
    document.body.appendChild(caixa);voltar.focus();
  };
}
function renderizar(d,modo){
  el("login").hidden=true;
  el("painel").hidden=false;
  el("cedula").hidden=!d.aberto;
  if(!d.aberto){el("fim").textContent="Votação encerrada. Só contam os votos salvos.";return;}
  if(modo==="prazo")return;
  el("fim").textContent="Cada escolha é salva automaticamente. Aguarde o ✓. Pode deixar o pijama para depois e mudar só uma categoria.";
  const lista=categorias(d);
  const lenda=el("descricao-final");
  if(lenda)lenda.textContent=(d.descricoes||{})["Campeão da Ceia"]||"Quem vencer mais categorias leva o troféu.";
  const nomes=d.nomes.slice().sort((a,b)=>a.localeCompare(b,"pt-BR",{sensitivity:"base"}));
  registradas.clear();falhas.clear();campos.clear();
  for(const cat of d.registradas||[])registradas.add(cat);
  if([...registradas].some(c=>!d.votos[c]))el("fim").textContent+=" Onde aparecer “Já votou”, seu voto anterior continua valendo. Escolha um nome apenas se quiser trocar.";
  const grupo=el("campos");
  grupo.textContent="";
  lista.forEach(([nome,pista],i)=>{
    const label=texto("label",(i+1)+". "+nome,grupo);
    label.className="categoria";
    texto("span",(d.descricoes||{})[nome]||pista,label);
    const select=texto("select","",label);
    if(d.fotos)galeria(label,select,nomes,d.fotos);
    const anterior=registradas.has(nome)&&!d.votos[nome];
    const oculto=new Option("✓ Já votou · manter escolha","__anterior");
    oculto.disabled=true;
    if(anterior)select.add(oculto);
    const vazio=new Option("","");
    select.add(vazio);
    for(const pessoa of nomes)select.add(new Option(pessoa,pessoa));
    select.value=d.votos[nome]||(anterior?"__anterior":"");
    const status=texto("span","",label);status.className="estado-voto";status.setAttribute("role","status");
    const repetir=texto("button","Tentar novamente",label);repetir.type="button";repetir.className="light";
    function atualizar(){
      const ok=registradas.has(nome);
      vazio.textContent=ok?"Retirar voto desta categoria":"Escolha alguém ou deixe em branco";
      repetir.hidden=!falhas.has(nome);
      select.disabled=gravando.has(nome);
      if(select.abrir)select.abrir.disabled=select.disabled;
      status.textContent=select.disabled?"Salvando…":!repetir.hidden?"⚠ Alteração sem confirmação. Confira a conexão e o prazo.":ok?"✓ Voto registrado":"Sem voto · opcional";
    }
    select.onchange=repetir.onclick=async()=>{
      if(gravando.has(nome)||!evento?.aberto)return;
      const candidato=select.value;
      gravando.add(nome);falhas.delete(nome);atualizar();progresso();
      const controller=new AbortController();
      const timeout=setTimeout(()=>controller.abort(),18000);
      try{
        const r=await fetch(config.Url.replace(/\/$/,"")+"/rest/v1/rpc/cedula_ceia",{
          method:"POST",headers:{apikey:config.Key,"Content-Type":"application/json"},
          body:JSON.stringify({token,dispositivo,categoria:nome,candidato}),signal:controller.signal,keepalive:true
        });
        if(!r.ok||!(await r.json()).ok)throw Error();
        if(anterior)oculto.remove();
        if(candidato)registradas.add(nome);else registradas.delete(nome);
      }catch{falhas.add(nome);}
      finally{clearTimeout(timeout);gravando.delete(nome);atualizar();progresso();}
    };
    campos.set(nome,select);atualizar();
  });
}
async function consultar(modo){
  if(aguardando)return;
  aguardando=true;
  el("entrar").disabled=true;
  if(modo!=="prazo"){
    el("campos").disabled=true;
    el("aviso").textContent="Abrindo votação…";
  }
  const controller=new AbortController();
  const timeout=setTimeout(()=>controller.abort(),18000);
  try{
    if(!config){
      const r=await fetch("appsettings.json",{cache:"no-store",signal:controller.signal});
      if(!r.ok)throw Error();
      config=await r.json();
    }
    const body={token};
    if(modo!=="prazo"){
      dispositivo=await window.dispositivoCeia(token);
      Object.assign(body,{dispositivo,categoria:null,candidato:null});
    }
    const r=await fetch(config.Url.replace(/\/$/,"")+"/rest/v1/rpc/"+(modo==="prazo"?"prazo_ceia":"cedula_ceia"),{
      method:"POST",headers:{apikey:config.Key,"Content-Type":"application/json"},
      body:JSON.stringify(body),signal:controller.signal
    });
    if(!r.ok)throw Error();
    let d=await r.json();
    if(modo==="prazo"){
      if(!d){el("cedula").hidden=true;el("fim").textContent="Acesso vencido. Peça o link atualizado.";evento=null;return;}
      d={...evento,...d};
    }
    if(d.admin){
      token="";el("codigo").value="";
      el("aviso").textContent="Para administrar a ceia, abra o painel completo e entre com seu token mestre.";
      return;
    }
    evento=d;
    ajuste=(Date.parse(r.headers.get("date"))||Date.now())-Date.now();
    const faltam=Date.parse(d.fim)-Date.now()-ajuste;
    proxima=Date.now()+(faltam>0?Math.min(30000,faltam):5000);
    if(modo!=="prazo")el("aviso").textContent="";
    renderizar(d,modo);
    relogio();
  }catch(err){
    proxima=Date.now()+10000;
    if(modo!=="prazo")el("aviso").textContent="Não foi possível entrar. Confira o token e a conexão.";
  }finally{
    clearTimeout(timeout);
    aguardando=false;
    el("campos").disabled=false;
    el("entrar").disabled=false;
    if(evento && evento.aberto)progresso();
  }
}
el("login").onsubmit=ev=>{ev.preventDefault();token=el("codigo").value.trim();consultar("entrar");};
el("cedula").onsubmit=ev=>ev.preventDefault();
el("sair").onclick=()=>location.replace("leve.html");
setInterval(relogio,1000);
el("aviso").textContent="";
if(token){el("codigo").value=token;consultar("entrar");}
