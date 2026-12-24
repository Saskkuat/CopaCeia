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
   if(["aplausos","risadas","suspense","grilos"].includes(nome)){
     clap=new Audio("audio/"+nome+(nome==="aplausos"?".mp3":".wav"));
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
 async function foto(ano,selo,pessoas,todos=false,mostrar=false){
   const canvas=document.createElement("canvas"),c=canvas.getContext("2d");
   const max=Math.max(...pessoas.map(p=>p.total));
   const fotos=await Promise.all(pessoas.map(p=>carregar(p.foto)));
   const grupo=pessoas.map((p,i)=>({...p,img:fotos[i],lenda:max>0&&p.total===max}));
   const destaque=todos?[]:grupo.filter(p=>p.lenda);
   const demais=todos?grupo:grupo.filter(p=>!p.lenda);
   const cols=todos?5:4,colOuro=3,largura=1800;
   const altura=todos?404:522;
   const topo=300,faixa=Math.ceil(destaque.length/colOuro)*660;
   const w=canvas.width=largura,h=canvas.height=topo+faixa+Math.ceil(demais.length/cols)*altura+190;
   const fundo=c.createRadialGradient(w/2,0,0,w/2,0,h);
   fundo.addColorStop(0,"#196455");fundo.addColorStop(1,"#021e1d");
   c.fillStyle=fundo;c.fillRect(0,0,w,h);
   c.strokeStyle="#ebc679";c.lineWidth=3;c.strokeRect(30,30,w-60,h-60);c.strokeRect(42,42,w-84,h-84);
   function linha(s,x,y,size,cor="#fff6d8",limite=w-140){
     c.fillStyle=cor;c.textAlign="center";c.font="bold "+size+"px Georgia,serif";c.fillText(s,x,y,limite);
   }
   linha("✦   COPA DA CEIA   •   "+ano+"   ✦",w/2,118,42,"#e5c47e");
   linha(todos?"Créditos da família":"Campeões da família",w/2,225,92);
   function retrato(p,x,y,r){
     c.save();c.beginPath();c.arc(x,y,r,0,Math.PI*2);
     c.fillStyle="#8c1933";c.fill();c.clip();
     if(p.img)c.drawImage(p.img,x-r,y-r,2*r,2*r);
     else linha(p.nome[0],x,y+r*.33,r);
     c.restore();c.strokeStyle=p.lenda?"#ffd45d":"#ffefd0";c.lineWidth=p.lenda?12:5;c.stroke();
   }
   function titulos(p,x,y,limite){
     const cats=p.categorias;
     for(let j=0;j<Math.min(3,cats.length);j++)
       linha(j===2&&cats.length>3?"e mais "+(cats.length-2)+" categorias":cats[j],x,y+j*31,26,"#fff6d8",limite);
   }
   if(destaque.length){
     c.fillStyle="#74172c";c.fillRect(46,topo-20,w-92,faixa);
     destaque.forEach((p,i)=>{
       const n=Math.min(colOuro,destaque.length-colOuro*Math.floor(i/colOuro));
       const x=w/2+(i%colOuro-(n-1)/2)*550,y=topo+Math.floor(i/colOuro)*660;
       linha("♛   LENDA DA CEIA   ♛",x,y+46,44,"#ffdc83",520);
       retrato(p,x,y+245,165);
       linha(p.nome,x,y+482,66,"#fff6d8",n===1?1250:530);
       linha(p.total+(p.total===1?" vitória":" vitórias"),x,y+530,38,"#ffd87a");
       titulos(p,x,y+565,520);
     });
   }
   demais.forEach((p,i)=>{
      const row=Math.floor(i/cols),n=Math.min(cols,demais.length-row*cols);
      const x=w/2+(i%cols-(n-1)/2)*(todos?330:420),y=topo+faixa+148+row*altura;
      retrato(p,x,y,todos?112:132);
      linha(p.nome,x,y+(todos?170:199),todos?38:44,"#fff6d8",todos?314:390);
      linha((p.lenda?"♛ ":"")+p.total+(p.total===1?" vitória":" vitórias"),x,y+(todos?211:250),30,"#ffd87a",315);
      if(todos)linha(p.votos+(p.votos===1?" voto recebido":" votos recebidos"),x,y+246,24,"#fff6d8",312);
      else titulos(p,x,y+290,390);
   });
   linha(selo|| (todos?"Obrigado por fazer parte desta festa!":"Feliz Natal, família!"),w/2,h-97,56,"#ffd87a");
   const a=document.createElement("a");a.download="Copa-da-Ceia-"+ano+(todos?"-creditos":"-campeoes")+(selo?"-simulacao":"")+".png";
   if(mostrar)return canvas.toDataURL("image/jpeg",.89);
   a.href=canvas.toDataURL("image/png");a.click();
 }
 async function preparar(){
   try{
     ctx=ctx||new (window.AudioContext||window.webkitAudioContext)();
     await ctx.resume();
   }catch{}
 }
 function sair(){
   if(document.fullscreenElement)return document.exitFullscreen();
   if(document.webkitFullscreenElement)return document.webkitExitFullscreen();
 }
 return {tela,sair,efeito,foto,preparar};
})();
