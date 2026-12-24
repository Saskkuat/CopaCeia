using System.Net.Http.Json;
using Microsoft.JSInterop;
namespace CopaCeia;

public partial class App
{
    record RespostaPalco(string? Chave,string? Codigo,bool Pareado,string? Comando);
    string chaveTela="",codigoTela="",statusTela="";
    bool rapido,soOuro;
    int sequencia;
    CancellationTokenSource? escuta;
    Lugar[] Lugares(Evento dados,string categoria) =>
        Podio(dados,categoria).Take(soOuro?1:3).ToArray();

    async Task<RespostaPalco> Transmitir(string acao,string chave,object dados,CancellationToken ct=default){
        using var req=new HttpRequestMessage(HttpMethod.Post,Config["Url"]!.TrimEnd('/')+"/rest/v1/rpc/palco_ceia");
        req.Headers.Add("apikey",Config["Key"]);
        req.Content=JsonContent.Create(new {acao,chave,dados});
        using var res=await Http.SendAsync(req,ct);
        res.EnsureSuccessStatusCode();
        return await res.Content.ReadFromJsonAsync<RespostaPalco>(ct)??throw new InvalidOperationException();
    }
    async Task LigarControle(){
        if(busy || chaveTela!="")return;
        busy=true;
        try{
            await JS.InvokeVoidAsync("gala.preparar");
            await JS.InvokeVoidAsync("noite.acordar",true);
            var r=await Transmitir("criar",token.Trim(),new {});
            chaveTela=r.Chave!;codigoTela=r.Codigo!;
            statusTela="Aguardando celular";
            escuta=new();
            _=Escutar(chaveTela,escuta.Token);
        }catch{statusTela="Não foi possível conectar. Confira a rede e a atualização do banco.";}
        finally{busy=false;}
    }
    void DesligarControle(){
        var chave=chaveTela;
        chaveTela=codigoTela=statusTela="";
        escuta?.Cancel();escuta?.Dispose();escuta=null;
        rapido=false;
        if(chave!="")_=Fechar(chave);
    }
    async Task Fechar(string chave){
        try{await Transmitir("fechar",chave,new {});}catch(HttpRequestException){}
    }
    string Passo=>$"{automatico}-{intervalo}-{fimShow}-{pagina}-{sequencia}-{stage}-{destino}-{abriu}-{busy}-{exibidos}-{reveal}-{rapido}-{simulacao}-{e?.Ano}";
    Dictionary<string,string> Comandos(){
        var c=new Dictionary<string,string>();
        if(e?.Admin!=true)return c;
        if(destino>=0){c["emergencia"]="■ Cortar todo o som";return c;}
        if(stage>=0){
            c["emergencia"]="■ Cortar todo o som";
            if(intervalo){c["intervalo"]="Continuar cerimônia";return c;}
            if(fimShow || pagina>=0){
                c["voltar"]="← Voltar";
                if(!fimShow){
                    if(pagina+1<Cartoes.Count){
                        c["automatico"]=automatico?"Ⅱ Pausar memórias":"▶ Continuar memórias";
                        c["memorias"]="Próximo slide →";
                    }
                    c["fechar"]="Fechar cortinas";
                }
                c["sair"]="Voltar ao painel";return c;
            }
            if(abriu){
                c["intervalo"]="Intervalo";
                if(stage>0)c["voltar"]="← Voltar uma cena";
                foreach(var nome in Sons)c[nome]=nome switch{"risadas"=>"😂 Risadas","grilos"=>"🦗 Grilos","suspense"=>"😯 Suspense",_=>"👏 Aplausos"};
                if(Slides[stage].Title==Festa){
                    c["memorias"]="📸 Memórias da Ceia";
                    c["fechar"]="Fechar cortinas";
                    c["creditos"]="Reiniciar créditos";
                    c["sair"]="Voltar ao painel";
                    return c;
                }
            }
        }
        if(stage<0 && (busy || escolhasTraje.Count>0))return c;
        if(stage<0){
            c["ensaio"]="Ensaiar com dados fictícios";
            if(!e.Aberto || DateTimeOffset.UtcNow+ajuste>=e.Fim)c["oficial"]="Iniciar premiação";
        }else if(!abriu)c["abrir"]="Bora lá";
        else{
            var s=Slides[stage];
            if(busy)c["pular"]="Revelar agora";
            else if(s.Names==null && !reveal){
                var faltam=Lugares(palco!,s.Title).Length-exibidos;
                c["revelar"]=faltam>1?$"Revelar {faltam}º lugar":faltam==1?"🥁 Revelar vencedor":"Ver resultado";
            }else{
                if(stage+1<Slides.Count)c["avancar"]="Avançar →";
                if(s.Names==null && Lugares(palco!,s.Title).Length>0){
                    c["discurso"]="🎤 Discurso · 30 s";
                    if(segundosDiscurso>0)c["fim"]="Encerrar discurso";
                    c["aplaudir"]="👏 Aplaudir novamente";
                }
                if(s.Title==Elenco)c["repetir"]="Repetir desfile";
            }
            if(busy || s.Title==Elenco){
                c["play"]="▶ Play";c["pausa"]="Ⅱ Pausa";c["stop"]="■ Stop";
                c["menos"]="Volume −";c["mais"]="Volume +";
            }
            c["silencio"]="Parar efeitos";
        }
        if(!busy){
            c[rapido?"podio":"rapido"]=rapido?"Mostrar pódio":"Só vencedor";
            if(stage>=0)c["sair"]="Voltar ao painel";
        }
        return c;
    }
    async Task Escutar(string chave,CancellationToken ct){
        while(!ct.IsCancellationRequested){
            try{
                var passo=Passo;
                var comandos=Comandos();
                var titulo=intervalo?"Intervalo":fimShow?"Feliz Natal":pagina>=0?$"Memórias da Ceia · {pagina+1}/{Cartoes.Count}":stage<0?"Painel":!abriu?"Cortinas":Titulo(Slides[stage].Title);
                var r=await Transmitir("tela",chave,new {passo,comandos,titulo,rapido,
                    selo=stage<0?"":Selo,tempo=segundosDiscurso,
                    volume=stage<0?0:volume[Faixa],
                    proxima=Proxima,inicio=stage<0?0:inicio,pausa=intervalo,indice=stage+1,total=Slides.Count},ct);
                if(ct.IsCancellationRequested)return;
                var info=r.Pareado?"Celular conectado":"Aguardando celular";
                if(info!=statusTela){statusTela=info;StateHasChanged();}
                if(r.Comando is string cmd && ((cmd=="emergencia" && stage>=0) || (passo==Passo && comandos.ContainsKey(cmd)))){
                    sequencia++;
                    var tarefa=Executar(cmd);
                    StateHasChanged();
                    await tarefa;
                    StateHasChanged();
                    continue;
                }
            }catch(OperationCanceledException) when(ct.IsCancellationRequested){return;}
            catch(HttpRequestException ex) when(ex.StatusCode==System.Net.HttpStatusCode.BadRequest){
                DesligarControle();statusTela="Sessão encerrada. Ative o controle novamente.";StateHasChanged();return;
            }
            catch(Exception){
                if(ct.IsCancellationRequested)return;
                statusTela="Reconectando…";StateHasChanged();
            }
            try{await Task.Delay(800,ct);}catch(OperationCanceledException){return;}
        }
    }
    async Task Executar(string cmd){
        switch(cmd){
            case "voltar":await VoltarCena();break;
            case "intervalo":await Intervalo();break;
            case "emergencia":await Calar();break;
            case "automatico":AlternarAlbum();break;
            case "memorias":await Memorias();break;
            case "fechar":await FecharShow();break;
            case "risadas":case "grilos":case "suspense":case "aplausos":await Efeito(cmd);break;
            case "rapido":case "podio":
                rapido=cmd=="rapido";
                if(!reveal && !busy){soOuro=rapido;exibidos=0;}
                break;
            case "ensaio":Start(Simular(e!),true);break;
            case "oficial":await Oficial();break;
            case "abrir":await Abrir();break;
            case "avancar":await Avancar();break;
            case "revelar":await MostrarLugar();break;
            case "pular":await Pular();break;
            case "discurso":await Discurso();break;
            case "fim":await FimDiscurso();break;
            case "aplaudir":await Ouro();break;
            case "repetir":Repetir();break;
            case "creditos":manualCreditos=false;rodadaCreditos++;break;
            case "play":case "pausa":case "stop":await Controle(cmd);break;
            case "menos":case "mais":await AjustarVolume(new Microsoft.AspNetCore.Components.ChangeEventArgs{Value=volume[Faixa]+(cmd=="mais"?10:-10)});break;
            case "silencio":await Efeito("silencio");break;
            case "sair":await SairPalco();break;
        }
    }

    static readonly string[] Sons=["aplausos","risadas","suspense","grilos"];
    record Lembranca(Guid Id,string Foto,string Legenda);
    record Cartao(string Titulo,string Texto,string? Foto=null,Cartao[]? Grupo=null);
    bool automatico;
    long proximoSlide;
    void AgendarSlide(){
        proximoSlide=Environment.TickCount64+7000;
        if(pagina<0 || pagina+1>=Cartoes.Count)automatico=false;
    }
    void AlternarAlbum(){automatico=!automatico;AgendarSlide();}
    bool AvancoAutomatico(){
        if(!automatico || fimShow || pagina<0 || intervalo || stage<0 ||
            Environment.TickCount64<proximoSlide || pagina+1>=Cartoes.Count)return false;
        pagina++;AgendarSlide();return true;
    }
    void Colagens(string titulo,IEnumerable<Cartao> fotos){
        foreach(var grupo in fotos.Chunk(4))
            Cartoes.Add(new(titulo,grupo[0].Texto,Grupo:grupo));
    }
    List<Cartao> Cartoes=new();
    int pagina=-1;
    bool intervalo,fimShow,offline;
    long inicio;
    string Proxima=>stage<0?"Cortinas":fimShow?"":pagina>=0?(pagina+1<Cartoes.Count?"Próxima memória":"Encerramento"):
        !abriu?Titulo(Slides[0].Title):stage+1<Slides.Count?Titulo(Slides[stage+1].Title):"Memórias ou encerramento";
    string mensagemAlbum="";
    static string Mensagem(Evento d)=>d.Frases?.GetValueOrDefault("Memórias da Ceia")??"Que a gente se lembre das risadas desta noite toda vez que se reunir.";
    readonly Dictionary<string,string> piadasDaNoite=new();
    string Piada(string cat,Evento d){
        if(d.Frases?.TryGetValue(cat,out var fraseSalva)==true)return fraseSalva;
        if(!piadasDaNoite.TryGetValue(cat,out var piada)){
            var i=Array.FindIndex(Guia,x=>x.Nome==cat);
            piada=i>=0 && Random.Shared.Next(2)==1?Alternativas[i]:Frase(cat,d);
            piadasDaNoite[cat]=piada;
        }
        return piada;
    }
    static readonly string[] Alternativas=[
        "O prêmio chegou antes de quem ganhou.",
        "Alguém avisa que a cerimônia já começou?",
        "A senha do Wi-Fi está gravada no troféu.",
        "Comprou o organizador antes de saber o que ia guardar.",
        "A votação acabou. O repeteco continua.",
        "O seguro do troféu já foi contratado.",
        "A produção pede que guarde o segredo por mais cinco segundos.",
        "O microfone será entregue com cronômetro e escolta.",
        "O único desfile em que vale chegar de pantufa.",
        "A família inteira já reconhece essa risada por áudio."];
    string frase="",legenda="",teste="";
    static readonly string[] Piadas=[
        "Mandou um “tô chegando” e ainda está procurando a chave.",
        "Se não vier buscar o prêmio, é porque não ouviu a pergunta.",
        "Provavelmente está assistindo à premiação pelo celular.",
        "O troféu já saiu para entrega. Frete grátis!",
        "Favor deixar um pouquinho para a sobremesa dos outros.",
        "Vamos entregar o troféu em plástico-bolha.",
        "Já sabia que ia ganhar e até quem ficou em segundo.",
        "Por segurança, o discurso tem limite de 30 segundos.",
        "Direto da passarela para a cama, sem trocar de roupa.",
        "Se ouvir uma gargalhada agora, o suspense acabou."];
    static string Frase(string cat,Evento? d){
        var i=Array.FindIndex(Guia,x=>x.Nome==cat);
        return d?.Frases?.GetValueOrDefault(cat)??(cat==Final?"A coroa é por um ano. A fama no grupo da família é para sempre.":i>=0?Piadas[i]:"O grupo da família não está preparado para esse resultado.");
    }
    async Task SalvarFrase(bool limpar){
        if(await Gerir("frase",categoriaTexto,null,limpar?null:frase.Trim())){
            frase=Frase(categoriaTexto,e);msg="Frase atualizada.";
        }
    }
    async Task IncluirFoto(){
        if(busy)return;
        try{
            var foto=await JS.InvokeAsync<string>("noite.imagem");
            if(await Gerir("lembranca",string.IsNullOrWhiteSpace(legenda)?"Natal de "+e!.Ano:legenda,null,foto)){
                legenda="";msg="Foto adicionada ao álbum.";
            }
        }catch(JSException){msg="Escolha uma foto JPG, PNG ou WebP de até 15 MB.";}
    }
    async Task RemoverFoto(Guid id){
        try{if(await JS.InvokeAsync<bool>("confirm","Remover esta foto do álbum atual?"))await Gerir("excluir_lembranca","foto",id);}
        catch(JSException){msg="Não foi possível confirmar a exclusão.";}
    }
    async Task Calar(){
        await Parar();await Efeito("silencio");busy=false;segundosDiscurso=null;numeroPalmas++;palmas=false;
    }
    async Task Intervalo(){
        if(!intervalo)await Calar();
        intervalo=!intervalo;
    }
    async Task VoltarCena(){
        if(destino>=0)return;
        await Calar();
        if(fimShow){fimShow=false;return;}
        if(pagina>=0){pagina--;automatico=false;return;}
        if(stage>0){stage-=2;Next();}
    }
    async Task FecharShow(){automatico=false;await Calar();fimShow=true;}
    async Task Memorias(){
        if(pagina<0){
            await Calar();
            var d=palco!;
            Cartoes.Clear();
            Colagens("Nossa noite",(d.Album??[]).Select(f=>new Cartao("",f.Legenda,f.Foto)));
            Colagens(Memorial,d.Memoria.Select(n=>new Cartao("",n,fotoMemoria?d.Fotos?.GetValueOrDefault(n):null)));
            Colagens(Infancia,d.Criancas.Select(n=>new Cartao("",n,fotoCriancas?d.Fotos?.GetValueOrDefault(n):null)));
            var premiados=new List<Cartao>();
            foreach(var cat in Ordenar(d).Append(Final)){
                if(Podio(d,cat).FirstOrDefault() is Lugar l)
                    foreach(var n in l.Nomes)premiados.Add(new(Titulo(cat),n,d.Fotos?.GetValueOrDefault(n)));
            }
            Colagens("Vencedores da noite",premiados);
            foreach(var todos in new[]{true,false}){
                var lista=Participantes(d,todos);
                if(lista.Length==0)continue;
                try{
                    var url=await JS.InvokeAsync<string>("gala.foto",d.Ano,simulacao?"ENSAIO":"",lista,todos,true);
                    Cartoes.Add(new(todos?"Nossa família":"Nossos campeões","",url));
                }catch(JSException){}
            }
            Cartoes.Add(new("Feliz Natal, família!",Mensagem(d)));
            automatico=true;
        }
        if(pagina+1>=Cartoes.Count)await FecharShow();else {pagina++;AgendarSlide();}
    }
    async Task AbrirAlbum(Evento d){
        Start(d);stage=Slides.Count-1;abriu=true;await Memorias();
    }
    async Task Testar(){
        busy=true;teste="Conferindo arquivos…";
        try{
            teste=await JS.InvokeAsync<string>("noite.teste",e!.Fotos,e.Figurinhas,e.Album,Config["Url"],Config["Key"]);
        }catch(JSException){teste="Não foi possível concluir o teste.";}
        finally{busy=false;}
    }
    record Ponto(int Cena,bool Rapido,bool Abriu);
    string ultimoPonto="";
    async Task ApagarCopia(){
        try{if(await JS.InvokeAsync<bool>("confirm","Apagar a cópia offline deste navegador?")){
            await JS.InvokeVoidAsync("noite.apagar");teste="Cópia local apagada.";
        }}catch(JSException){teste="Não foi possível apagar a cópia.";}
    }
    async Task PrepararOffline(){
        if(e is not {Admin:true,Aberto:false,Show:true} d)return;
        var anterior=e;
        await Enviar(false);
        if(ReferenceEquals(e,anterior)||e is not {Admin:true,Aberto:false,Show:true}){teste="Não consegui atualizar os resultados.";return;}
        d=e;
        busy=true;teste="Salvando no notebook…";
        try{
            await JS.InvokeVoidAsync("noite.salvar",token.Trim(),d with{Eleitores=null,Copias=null,Historico=null,Votos=new()});
            teste="Cópia offline pronta neste navegador.";
        }catch(JSException){teste="Falha ao salvar. Confira a conexão e o espaço livre.";}
        finally{busy=false;}
    }
    async Task Retomar(){
        busy=true;
        try{
            var d=await JS.InvokeAsync<Evento>("noite.ler",token.Trim());
            if(!d.Admin||d.Aberto||!d.Show)throw new InvalidOperationException();
            e=d;offline=true;Start(d);
            var p=await JS.InvokeAsync<Ponto?>("noite.ponto",d.Ano);
            if(p!=null){stage=Math.Clamp(p.Cena,0,Slides.Count-1);soOuro=rapido=p.Rapido;abriu=p.Abriu||stage>0;}
            msg="";
        }catch{
            if(offline)await Exit();
            msg="Confira o token mestre e se a cópia foi preparada neste navegador.";
        }
        finally{busy=false;}
    }
}
