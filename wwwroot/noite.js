window.noite=(()=>{
 const versao=new URL(document.currentScript.src).searchParams.get("v");
 const nome="ceia-site-"+versao;
 const encoder=new TextEncoder();
 // O navegador exige o gesto local antes das chamadas assíncronas do Blazor.
 document.addEventListener("click",ev=>{
   if(!ev.isTrusted||!ev.target.closest?.("button[data-palco]")||document.fullscreenElement||document.webkitFullscreenElement)return;
   const raiz=document.documentElement;
   try{(raiz.requestFullscreen||raiz.webkitRequestFullscreen)?.call(raiz)?.catch(()=>{});}catch{}
 },true);
 let lock,ativo=false;
 async function acordar(valor){
   ativo=valor;
   if(!valor){await lock?.release();lock=null;return}
   if(!lock||lock.released)try{lock=await navigator.wakeLock.request("screen")}catch{}
 }
 document.addEventListener("visibilitychange",()=>{if(ativo&&!document.hidden)acordar(true)});
 async function imagem(){
   const input=document.getElementById("lembranca"),f=input.files[0];input.value="";
   if(!f||f.size>15*1024*1024||!["image/jpeg","image/png","image/webp"].includes(f.type))throw Error();
   const img=await createImageBitmap(f);
   const fator=Math.min(1,1440/Math.max(img.width,img.height));
   const c=document.createElement("canvas");
   c.width=Math.max(1,Math.round(img.width*fator));c.height=Math.max(1,Math.round(img.height*fator));
   c.getContext("2d").drawImage(img,0,0,c.width,c.height);img.close();
   for(let q=.88;q>.1;q-=.1){
     const data=c.toDataURL("image/jpeg",q);
     if(data.length<=240000)return data;
   }
   throw Error();
 }
 async function teste(fotos,figuras,album,url,key){
   await acordar(true);
   const sons=["aplausos.mp3","tambores.mp3","trompetes.mp3","risadas.wav","grilos.wav","suspense.wav"];
   const erros=[];
   const ouvir=gala.efeito("aplausos",50).catch(()=>erros.push("reprodução"));
   const rede=fetch(url.replace(/\/$/,"")+"/rest/v1/rpc/versao_ceia",{method:"POST",headers:{apikey:key,"Content-Type":"application/json"},body:"{}",signal:AbortSignal.timeout(9000)}).then(async r=>{if(!r.ok||Number(await r.json())<10)erros.push("banco desatualizado")}).catch(()=>erros.push("rede"));
   const imgs=[...Object.values(fotos||{}),...Object.values(figuras||{}),...(album||[]).map(f=>f.foto)];
   for(const src of imgs){
     const img=new Image();img.src=src;
     try{await img.decode()}catch{erros.push("imagem "+(imgs.indexOf(src)+1))}
   }
   const ctx=new AudioContext();
   for(const som of sons){
     try{const r=await fetch("audio/"+som,{signal:AbortSignal.timeout(12000)});
       await ctx.decodeAudioData(await r.arrayBuffer());
     }catch{erros.push(som)}
   }
   await ctx.close();await Promise.all([rede,ouvir]);
   return (erros.length?"Verifique "+erros.join(", "):"Conexão, imagens e sons OK.")+" • "+imgs.length+" imagens • "+(lock&&!lock.released?"Tela ativa":"Desative a suspensão no dispositivo");
 }
 async function chave(token,salt){
   const fonte=await crypto.subtle.importKey("raw",encoder.encode(token),"PBKDF2",false,["deriveKey"]);
   return crypto.subtle.deriveKey({name:"PBKDF2",iterations:600000,salt,hash:"SHA-256"},fonte,{name:"AES-GCM",length:256},false,["encrypt","decrypt"]);
 }
 async function salvar(token,d){
   if(!d.admin||d.aberto||!d.show||!token)throw Error();
   await acordar(true);
   await navigator.serviceWorker.register("offline.js?v="+versao);
   await navigator.serviceWorker.ready;
   const site=await caches.open(nome);
   const r=await fetch("arquivos.txt",{cache:"no-store"});
   if(!r.ok)throw Error();
   const arquivos=(await r.text()).trim().split(/\s+/);
   if(!arquivos.includes("index.html"))throw Error();
   for(let i=0;i<arquivos.length;i+=12){
     await site.addAll(arquivos.slice(i,i+12).map(f=>new Request(new URL(f,document.baseURI),{cache:"reload"})));
   }
   const salt=crypto.getRandomValues(new Uint8Array(16)),iv=crypto.getRandomValues(new Uint8Array(12));
   const dados=await crypto.subtle.encrypt({name:"AES-GCM",iv},await chave(token,salt),encoder.encode(JSON.stringify(d)));
   await (await caches.open("ceia-privada")).put("edicao",new Response(new Blob([salt,iv,dados])));
   for(const c of await caches.keys())if(c.startsWith("ceia-site-")&&c!==nome)await caches.delete(c);
 }
 async function ler(token){
   const arq=await (await caches.open("ceia-privada")).match("edicao");
   const bytes=new Uint8Array(await arq.arrayBuffer());
   const plain=await crypto.subtle.decrypt({name:"AES-GCM",iv:bytes.slice(16,28)},await chave(token,bytes.slice(0,16)),bytes.slice(28));
   await acordar(true);
   return JSON.parse(new TextDecoder().decode(plain));
 }
 function marcar(ano,ponto){localStorage.setItem("ceia.cena."+ano,JSON.stringify(ponto))}
 function ponto(ano){return JSON.parse(localStorage.getItem("ceia.cena."+ano)||"null")}
 async function apagar(){await caches.delete("ceia-privada");for(const k of Object.keys(localStorage))if(k.startsWith("ceia.cena."))localStorage.removeItem(k)}
 return {acordar,imagem,teste,salvar,ler,marcar,ponto,apagar};
})();
