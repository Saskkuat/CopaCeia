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
let verificacao;
const campos=new Map();
function texto(tag,value,container){
  const node=document.createElement(tag);
  node.textContent=value;
  container.appendChild(node);
  return node;
}
function progresso(){
  const total=campos.size;
  const feitas=Array.from(campos.values()).filter(c=>c.value).length;
  el("contagem").textContent=feitas+" de "+total+" preenchidas";
  el("barra").max=total;el("barra").value=feitas;
  el("salvar").disabled=aguardando||feitas!==total||!evento.aberto;
  el("pendentes").textContent=feitas===total?"Tudo preenchido. Salve para confirmar.":"Preencha as "+total+" categorias antes de salvar.";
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
  abrir.className="ver-foto";abrir.type="button";
  abrir.onclick=()=>{
    const caixa=document.createElement("div");
    caixa.className="seletor";caixa.setAttribute("role","dialog");
    const sec=texto("section","",caixa);
    const voltar=texto("button","Voltar à cédula",sec);
    voltar.className="light";
    voltar.onclick=()=>{caixa.remove();abrir.focus();};
    const lista=texto("div","",sec);lista.className="opcoes-fotos";
    for(const n of nomes){
      const b=texto("button","",lista);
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
  el("fim").textContent=d.aberto?"Vote em todas as categorias e salve no final.":"Votação encerrada.";
  const lista=categorias(d);
  const lenda=el("descricao-final");
  if(lenda)lenda.textContent=(d.descricoes||{})["Campeão da Ceia"]||"Quem vencer mais categorias leva o troféu.";
  const nomes=d.nomes.slice().sort((a,b)=>a.localeCompare(b,"pt-BR",{sensitivity:"base"}));
  if(!d.aberto || modo==="prazo")return;
  el("fim").textContent=d.votou?"Voto registrado. Para alterar, preencha novamente todas as categorias.":"Vote em todas as categorias e salve no final.";
  campos.clear();
  const grupo=el("campos");
  grupo.textContent="";
  lista.forEach(([nome,pista],i)=>{
    const label=texto("label",(i+1)+". "+nome,grupo);
    label.className="categoria";
    texto("span",(d.descricoes||{})[nome]||pista,label);
    const select=texto("select","",label);
    if(d.fotos)galeria(label,select,nomes,d.fotos);
    select.required=true;
    select.add(new Option("Escolha alguém",""));
    for(const pessoa of nomes)select.add(new Option(pessoa,pessoa));
    select.value="";
    select.onchange=()=>{el("aviso").textContent="";progresso();};
    campos.set(nome,select);
  });
  if(d.votou)el("aviso").textContent="Voto registrado. Por sigilo, as escolhas não são exibidas. Para alterar, preencha a cédula inteira novamente.";
}
async function consultar(modo){
  if(modo==="salvar" && verificacao)verificacao.abort();
  else if(aguardando)return;
  aguardando=true;
  el("entrar").disabled=true;
  if(modo!=="prazo"){
    el("campos").disabled=true;
    el("salvar").disabled=true;
    el("aviso").textContent=modo==="salvar"?"Salvando…":"Abrindo votação…";
  }
  const controller=new AbortController();
  verificacao=modo==="prazo"?controller:null;
  const timeout=setTimeout(()=>controller.abort(),18000);
  try{
    if(!config){
      const r=await fetch("appsettings.json",{cache:"no-store",signal:controller.signal});
      if(!r.ok)throw Error();
      config=await r.json();
    }
    const body={token};
    if(modo==="salvar"){
      body.escolha={};
      campos.forEach((c,n)=>body.escolha[n]=c.value);
    }
    const r=await fetch(config.Url.replace(/\/$/,"")+"/rest/v1/rpc/"+(modo==="prazo"?"prazo_ceia":"copa"),{
      method:"POST",headers:{apikey:config.Key,"Content-Type":"application/json"},
      body:JSON.stringify(body),signal:controller.signal
    });
    if(!r.ok)throw Error();
    let d=await r.json();
    if(modo==="prazo" && verificacao!==controller)return;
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
    if(modo==="salvar"){
      const modal=el("sucesso");
      if(modal.showModal)modal.showModal();
      else alert("Voto salvo com sucesso!");
    }
  }catch(err){
    proxima=Date.now()+10000;
    if(modo!=="prazo")el("aviso").textContent=modo==="salvar"?"Não foi possível confirmar o voto. Confira a conexão e o prazo.":"Não foi possível entrar. Confira o token e a conexão.";
  }finally{
    clearTimeout(timeout);
    if(modo==="prazo" && verificacao!==controller)return;
    verificacao=null;
    aguardando=false;
    el("campos").disabled=false;
    el("entrar").disabled=false;
    if(evento && evento.aberto)progresso();
  }
}
el("login").onsubmit=ev=>{ev.preventDefault();token=el("codigo").value.trim();consultar("entrar");};
el("cedula").onsubmit=ev=>{ev.preventDefault();consultar("salvar");};
el("sair").onclick=()=>location.replace("leve.html");
setInterval(relogio,1000);
el("aviso").textContent="";
if(token){el("codigo").value=token;consultar("entrar");}
