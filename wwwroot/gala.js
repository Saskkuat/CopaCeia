window.gala=(()=>{
 let ctx,bus,clap;
 function tela(){
   if(document.fullscreenElement)return document.exitFullscreen();
   if(document.documentElement.requestFullscreen)return document.documentElement.requestFullscreen();
   if(document.documentElement.webkitRequestFullscreen)return document.documentElement.webkitRequestFullscreen();
   throw Error("Tela cheia indisponível");
 }
 function efeito(nome,volume){
   if(clap){clap.pause();clap=null;}
   if(bus){bus.disconnect();bus=null;}
   if(nome==="silencio")return;
   if(nome==="aplausos"){
     clap=new Audio("audio/aplausos.mp3");
     clap.volume=volume/100;
     return clap.play();
   }
   ctx=ctx||new (window.AudioContext||window.webkitAudioContext)();
   ctx.resume();
   bus=ctx.createGain();bus.gain.value=volume/100*.32;bus.connect(ctx.destination);
   const inicio=ctx.currentTime+.025;
   function nota(t,f,dur,v,onda){
     const o=ctx.createOscillator(),g=ctx.createGain();
     o.type=onda;o.frequency.value=f;
     o.connect(g).connect(bus);
     g.gain.setValueAtTime(.0001,inicio+t);
     g.gain.exponentialRampToValueAtTime(v,inicio+t+.025);
     g.gain.exponentialRampToValueAtTime(.0001,inicio+t+dur);
     o.start(inicio+t);o.stop(inicio+t+dur);
   }
   if(nome==="abertura"){
     [392,523,659,784,988,1047,1319,1568].forEach((f,i)=>{
       nota(i*.19,f,1.8,.24+i*.047,"sine");
       nota(i*.19,f*2.01,.6,.1,"sine");
     });
     for(const f of [196,262,330,392])nota(1.35,f,2.6,.42,"triangle");
   }else{
     const fim=nome==="fim";
     (fim?[784,659,523,392,523]:[392,523,659,784]).forEach((f,i)=>{
       const t=i*(fim?.24:.12),d=i===(fim?4:3)?1.6:.5;
       nota(t,f,d,.56,"triangle");nota(t,f/2,d,.32,"triangle");nota(t,f*1.5,d,.16,"sine");
     });
   }
 }
 function carregar(src){
   return new Promise(ok=>{
     if(!src || !src.startsWith("data:image/"))return ok(null);
     const img=new Image();img.onload=()=>ok(img);img.onerror=()=>ok(null);img.src=src;
   });
 }
 async function foto(ano,selo,premiados){
   const canvas=document.createElement("canvas"),c=canvas.getContext("2d");
   const cols=Math.min(4,premiados.length),rows=Math.ceil(premiados.length/cols);
   const w=canvas.width=1800,h=canvas.height=440+rows*505;
   const fundo=c.createRadialGradient(w/2,0,0,w/2,0,h);
   fundo.addColorStop(0,"#196455");fundo.addColorStop(1,"#021e1d");
   c.fillStyle=fundo;c.fillRect(0,0,w,h);
   c.strokeStyle="#ebc679";c.lineWidth=3;c.strokeRect(30,30,w-60,h-60);
   c.strokeRect(42,42,w-84,h-84);
   function linha(s,x,y,size,cor="#fff6d8",max=w-140){
     c.fillStyle=cor;c.textAlign="center";c.font="bold "+size+"px Georgia,serif";c.fillText(s,x,y,max);
   }
   linha("✦   COPA DA CEIA   •   "+ano+"   ✦",w/2,118,42,"#e5c47e");
   linha("Campeões da família",w/2,225,92);
   const imgs=await Promise.all(premiados.map(p=>carregar(p.foto)));
   premiados.forEach((p,i)=>{
      const row=Math.floor(i/cols),n=Math.min(cols,premiados.length-row*cols);
      const x=w/2+(i%cols-(n-1)/2)*420,y=430+row*505;
      const ouro=p.total===premiados[0].total;
      c.save();c.beginPath();c.arc(x,y,132,0,Math.PI*2);
      c.fillStyle="#8c1933";c.fill();c.clip();
      if(imgs[i])c.drawImage(imgs[i],x-132,y-132,264,264);
      else linha(p.nome[0],x,y+44,130);
      c.restore();c.strokeStyle=ouro?"#ffd45d":"#ffefd0";c.lineWidth=ouro?12:5;c.stroke();
      linha(p.nome,x,y+199,44,"#fff6d8",390);
      linha((ouro?"★ Lenda da Ceia · ":"")+p.total+(p.total===1?" vitória":" vitórias"),x,y+250,30,"#ffd87a",394);
      const cats=p.categorias;
      for(let j=0;j<Math.min(3,cats.length);j++)
       linha(j===2&&cats.length>3?"e mais "+(cats.length-2)+" categorias":cats[j],x,y+295+j*30,25,"#fff6d8",390);
   });
   linha(selo||"Feliz Natal, família!",w/2,h-97,56,"#ffd87a");
   const a=document.createElement("a");a.download="Copa-da-Ceia-"+ano+(selo?"-simulacao":"")+".png";
   a.href=canvas.toDataURL("image/png");a.click();
 }
 function sair(){
   if(document.fullscreenElement)return document.exitFullscreen();
   if(document.webkitFullscreenElement)return document.webkitExitFullscreen();
 }
 return {tela,sair,efeito,foto};
})();
