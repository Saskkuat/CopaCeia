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
let audio;
function drum(){
  const ctx=audio||(audio=new (typeof AudioContext==="function"?AudioContext:window.webkitAudioContext)());
  ctx.resume();
  const out=ctx.createDynamicsCompressor();
  out.connect(ctx.destination);
  const noise=ctx.createBuffer(1,ctx.sampleRate*2,ctx.sampleRate);
  const data=noise.getChannelData(0);
  for(let i=0;i<data.length;i++)data[i]=Math.random()*2-1;
  function strike(t,vol,tail,frequency,metal=false){
    const g=ctx.createGain();
    g.gain.setValueAtTime(.0001,t);
    g.gain.exponentialRampToValueAtTime(vol,t+.002);
    g.gain.exponentialRampToValueAtTime(.0001,t+tail);
    g.connect(out);
    if(frequency){
      const osc=ctx.createOscillator();
      osc.frequency.setValueAtTime(frequency*1.5,t);
      osc.frequency.exponentialRampToValueAtTime(frequency,t+.035);
      osc.connect(g);osc.start(t);osc.stop(t+tail);
    }else{
      const src=ctx.createBufferSource(),filter=ctx.createBiquadFilter();
      src.buffer=noise;
      filter.type=metal?"highpass":"bandpass";
      filter.frequency.value=metal?5500:2400+Math.random()*850;
      filter.Q.value=.6;
      src.connect(filter).connect(g);src.start(t,metal?0:Math.random());src.stop(t+tail);
    }
  }
  const start=ctx.currentTime+.025;
  for(let i=0;i<58;i++){
    const p=i/58,t=start+i*.058+Math.random()*.004;
    const v=(.11+.46*p*p)*(i%4===0?1:.65+Math.random()*.2);
    strike(t,v,.22,0);strike(t,v*.43,.16,i%2?172:187);
    strike(t+.022,v*.23,.095,0);
  }
  const end=start+3.4;
  strike(end,.8,.75,78);strike(end,.66,1.9,0,true);
  [523,659,784,1046].forEach((f,i)=>strike(end+i*.085,.115,1.2,f));
}
