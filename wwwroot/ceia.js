let entrada=new URLSearchParams(location.hash.slice(1)).get("voto");
function mostrarConfirmacao(dialog){dialog.showModal();}
function baixar(nome,dados){
  const link=document.createElement("a");
  link.href=URL.createObjectURL(new Blob([JSON.stringify(dados,null,2)],{type:"application/json"}));
  link.download=nome;
  link.click();
  setTimeout(()=>URL.revokeObjectURL(link.href),30000);
}
if(entrada) history.replaceState(null,"",location.pathname+location.search);
function convite(){
  const codigo=entrada;
  entrada=null;
  return codigo||"";
}
async function retrato(input){
  const f=input.files[0];
  if(!f || !["image/jpeg","image/png","image/webp"].includes(f.type) || f.size>15*1024*1024)
    throw Error("Arquivo inválido");
  const img=new Image();
  const url=URL.createObjectURL(f);
  try {
    await new Promise((ok,fail)=>{img.onload=ok;img.onerror=fail;img.src=url;});
  } finally {URL.revokeObjectURL(url);}
  const lado=Math.min(img.width,img.height);
  const c=document.createElement("canvas");
  c.height=c.width=420;
  c.getContext("2d").drawImage(img,(img.width-lado)/2,(img.height-lado)/2,lado,lado,0,0,420,420);
  input.value="";
  for(let q=.84;q>.2;q-=.15){
    const url=c.toDataURL("image/jpeg",q);
    if(url.length<=160000)return url;
  }
  throw Error("Imagem grande");
}
async function lerFigurinha(id){
  const input=document.getElementById(id);
  const f=input.files[0];
  input.value="";
  if(!f || f.size>15*1024*1024 || !/^image\/(webp|gif|jpeg|png)$/.test(f.type))
    throw Error("Arquivo inválido");
  const img=new Image();
  const url=URL.createObjectURL(f);
  try{
    await new Promise((ok,fail)=>{img.onload=ok;img.onerror=fail;img.src=url;});
    if(f.size<=120*1024 && Math.max(img.width,img.height)<=2048){
      return await new Promise((ok,fail)=>{
        const reader=new FileReader();
        reader.onload=()=>ok(reader.result);
        reader.onerror=fail;
        reader.readAsDataURL(f);
      });
    }
    if(f.type==="image/gif")throw Error("GIF grande");
    const canvas=document.createElement("canvas");
    for(const lado of [480,360,240,160]){
      const k=Math.min(1,lado/Math.max(img.width,img.height));
      canvas.width=Math.max(1,Math.round(img.width*k));
      canvas.height=Math.max(1,Math.round(img.height*k));
      canvas.getContext("2d").drawImage(img,0,0,canvas.width,canvas.height);
      const data=canvas.toDataURL("image/webp",.82);
      if(data.length<=165000)return data;
    }
    throw Error("Arquivo grande");
  }finally{URL.revokeObjectURL(url);}
}

// Os MP3 acompanham o site. Apenas substituições temporárias usam URLs blob.
const mp3Ceia={trompetes:"audio/trompetes.mp3",tambores:"audio/tambores.mp3"};
const videosCeia={trompetes:"HtKsV-HO82U",tambores:"ONuXhwk3BF0"};
const faixasLocais=new Map();
let encerrarFaixa=null, apiVideo;
function musicaLocal(faixa,remover){
  const input=document.getElementById(faixa);
  const f=input.files[0];
  if(!remover && !f)return faixasLocais.get(faixa)?.nome||"";
  const antiga=faixasLocais.get(faixa);
  if(antiga)URL.revokeObjectURL(antiga.url);
  faixasLocais.delete(faixa);
  input.value="";
  if(remover)return "";
  faixasLocais.set(faixa,{url:URL.createObjectURL(f),nome:f.name});
  return f.name;
}
function carregarYouTube(){
  if(window.YT && YT.Player)return Promise.resolve();
  if(!apiVideo)apiVideo=new Promise((ok,fail)=>{
    const script=document.createElement("script");
    const tempo=setTimeout(fail,12000);
    window.onYouTubeIframeAPIReady=()=>{clearTimeout(tempo);ok();};
    script.src="https://www.youtube.com/iframe_api";
    script.onerror=fail;
    document.head.appendChild(script);
  }).catch(err=>{apiVideo=null;throw err;});
  return apiVideo;
}
let canal=null;
function nivelTrilha(valor){
  if(canal)canal.volume(Number(valor));
}
function controlarTrilha(acao){
  if(!canal)return false;
  if(acao==="play")canal.play();
  if(acao==="pausa")canal.pause();
  return true;
}
function pararTrilha(){if(encerrarFaixa)encerrarFaixa("parado");}
function tocarTrilha(faixa,volume=80,usarYouTube=false){
  pararTrilha();
  const host=document.getElementById("trilha");
  if(!host || !videosCeia[faixa])return "erro";
  return new Promise(resolve=>{
    let player,audio,finalizado=false;
    const fim=motivo=>{
      if(finalizado)return;
      finalizado=true;
      encerrarFaixa=null;
      canal=null;
      if(audio)audio.pause();
      if(player)player.destroy();
      host.replaceChildren();
      resolve(motivo);
    };
    encerrarFaixa=fim;
    let pronto=false;
    let pausado=false;
    canal={
      play(){
        pausado=false;
        if(audio)audio.play().catch(()=>{host.textContent="Pressione Play para iniciar o áudio.";});
        else if(pronto)player.playVideo();
      },
      pause(){
        pausado=true;
        if(audio)audio.pause();
        if(pronto)player.pauseVideo();
      },
      volume(v){
        volume=Math.max(0,Math.min(100,v));
        if(audio)audio.volume=volume/100;
        if(pronto)player.setVolume(volume);
      }
    };
    const local=faixasLocais.get(faixa);
    if(local || !usarYouTube){
      audio=new Audio(local ? local.url : mp3Ceia[faixa]);
      canal.volume(volume);
      audio.onended=()=>fim("fim");
      audio.onerror=()=>fim("erro");
      audio.onplaying=()=>{if(!finalizado)host.textContent="";};
      canal.play();
      return;
    }
    host.textContent="Carregando vídeo…";
    carregarYouTube().then(()=>{
      if(finalizado)return;
      const alvo=document.createElement("div");
      host.replaceChildren(alvo);
      player=new YT.Player(alvo,{
        videoId:videosCeia[faixa],width:356,height:200,
        playerVars:{playsinline:1,controls:1,origin:location.origin},
        events:{
          onReady:ev=>{
            if(finalizado)return;
            player=ev.target;
            pronto=true;
            canal.volume(volume);
            if(!pausado)canal.play();
          },
          onStateChange:ev=>{if(ev.data===YT.PlayerState.ENDED)fim("fim");},
          onError:()=>fim("erro")
        }
      });
    }).catch(()=>fim("erro"));
  });
}
