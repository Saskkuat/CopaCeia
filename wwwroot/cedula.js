// Um segredo aleatório por navegador. O token e as escolhas não ficam no armazenamento.
window.dispositivoCeia=(()=>{
 const hex=bytes=>Array.from(bytes,n=>n.toString(16).padStart(2,"0")).join("");
 let segredo;
 return async token=>{
   if(!segredo){
     segredo=hex(crypto.getRandomValues(new Uint8Array(32)));
     try{
       const salvo=localStorage.getItem("ceia.navegador");
       if(/^[0-9a-f]{64}$/.test(salvo))segredo=salvo;
       else localStorage.setItem("ceia.navegador",segredo);
     }catch{} // Navegação sem armazenamento continua permitindo votar.
   }
   const bytes=new TextEncoder().encode(segredo+":"+token);
   return hex(new Uint8Array(await crypto.subtle.digest("SHA-256",bytes)));
 };
})();
