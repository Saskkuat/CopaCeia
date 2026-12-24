using Microsoft.AspNetCore.Components;
using Microsoft.JSInterop;
using System.Net.Http.Json;

namespace CopaCeia;

public partial class App : IDisposable
{
    // O banco e os registros de edições anteriores usam esta chave.
    const string Final = "Campeão da Ceia";
    const string Festa = "Créditos finais";
    static Dictionary<string,int> Trofeus(Evento dados)
    {
        var ganhos=new Dictionary<string,int>();
        foreach(var grupo in dados.Placar.Where(x=>dados.Categorias.Contains(x.Categoria) && x.Categoria!=Final)
            .GroupBy(x=>x.Categoria)){
            var maior=grupo.Max(x=>x.Total);
            if(maior<=0)continue;
            foreach(var nome in grupo.Where(x=>x.Total==maior).Select(x=>x.Nome).Distinct())
                ganhos[nome]=ganhos.GetValueOrDefault(nome)+1;
        }
        return ganhos;
    }
    static readonly (string Nome,string Texto)[] Guia = [
        ("Tô Chegando","Quem sempre chega atrasado."),
        ("Modo Avião","Quem é mais desligado."),
        ("Wi-Fi da Ceia","Quem fica mais grudado no celular."),
        ("Rei / Rainha dos Cacarecos","Quem mais comprou tranqueira online no ano."),
        ("Prato de Ouro","Quem mais come"),
        ("Desastre Natural","Quem é mais desastrado."),
        ("Detetive da Família","Quem descobre tudo primeiro, antes de todo mundo, e sabe de todas as fofocas."),
        ("Papagaio de Ouro","Quem mais fala e não deixa ninguém falar."),
        ("Capa de Revista - Melhor Pijama","Melhor pijama da ceia."),
        ("Melhor Risada","Quem fez todo mundo rir mais no ano.")
    ];
    static string Titulo(string cat) => cat==Final ? "Lenda da Ceia" : cat;
    static string Descricao(string cat,Evento? dados=null) => dados?.Descricoes?.GetValueOrDefault(cat) ?? (cat==Final ? "Quem foi o melhor no geral, somando tudo."
        : Guia.FirstOrDefault(x=>x.Nome==cat).Texto ?? "");
    static IEnumerable<string> Ordenar(Evento d) => d.Categorias.OrderBy(c=>{
        var pos=Array.FindIndex(Guia,x=>x.Nome==c);
        return pos<0 ? int.MaxValue : pos;
    });
    string dispositivo="";
    readonly HashSet<string> gravando=new(),ocultas=new();
    readonly Dictionary<string,string> falhas=new(),pendentes=new();
    void LimparVotos(){
        dispositivo="";ocultas.Clear();gravando.Clear();falhas.Clear();pendentes.Clear();
    }
    bool Registrada(string cat)=>ocultas.Contains(cat)||e!.Votos.ContainsKey(cat);
    int Faltam=>e!.Categorias.Count(c=>!Registrada(c));
    string Selecionado(string cat)=>pendentes.GetValueOrDefault(cat)??falhas.GetValueOrDefault(cat)??
        e!.Votos.GetValueOrDefault(cat)??(ocultas.Contains(cat)?"__anterior":"");
    string EstadoVoto(string cat)=>gravando.Contains(cat)?"Salvando…":falhas.ContainsKey(cat)?
        "⚠ Alteração sem confirmação. Confira a conexão e o prazo.":Registrada(cat)?
        (Demo?"✓ Ensaio":"✓ Voto registrado"):"Sem voto · opcional";
    Task EscolherFoto(string nome){
        var cat=categoriaFotos;categoriaFotos="";
        return Gravar(cat,nome);
    }
    record Recibo(bool Ok);
    async Task Gravar(string cat,string nome){
        if(e is not {Admin:false,Aberto:true} atual || busy || !gravando.Add(cat))return;
        pendentes[cat]=nome;falhas.Remove(cat);
        try{
            if(!Demo){
                using var req=new HttpRequestMessage(HttpMethod.Post,Config["Url"]!.TrimEnd('/')+"/rest/v1/rpc/cedula_ceia");
                req.Headers.Add("apikey",Config["Key"]);
                req.Content=JsonContent.Create(new {token=token.Trim(),dispositivo,categoria=cat,candidato=nome});
                using var limite=new CancellationTokenSource(TimeSpan.FromSeconds(18));
                using var res=await Http.SendAsync(req,limite.Token);
                res.EnsureSuccessStatusCode();
                if((await res.Content.ReadFromJsonAsync<Recibo>(limite.Token))?.Ok!=true)throw new HttpRequestException();
            }
            if(e?.Votos==atual.Votos){
                ocultas.Remove(cat);
                Change(cat,nome);
            }
        }catch(Exception ex) when(ex is HttpRequestException or OperationCanceledException or System.Text.Json.JsonException){
            if(e?.Votos==atual.Votos)falhas[cat]=nome;
        }finally{pendentes.Remove(cat);gravando.Remove(cat);}
    }
    readonly PeriodicTimer relogio = new(TimeSpan.FromSeconds(1));
    TimeSpan ajuste;
    string restante="";
    DateTimeOffset proximaConsulta;
    protected override void OnInitialized() => _=Contar();
    void Sincronizar(DateTimeOffset? servidor)
    {
        var agora=DateTimeOffset.UtcNow;
        ajuste=(servidor??agora)-agora;
        var fim=e!.Fim-ajuste;
        proximaConsulta=fim>agora && fim<agora.AddSeconds(30)?fim:agora.AddSeconds(30);
        AtualizarRelogio();
    }
    public void Dispose(){escuta?.Cancel();escuta?.Dispose();relogio.Dispose();}
    void AtualizarRelogio()
    {
        var segundos=Math.Max(0,Math.Ceiling((e!.Fim-DateTimeOffset.UtcNow-ajuste).TotalSeconds));
        var t=TimeSpan.FromSeconds(segundos);
        restante=(t.Days>0?$"{t.Days}d ":"")+t.ToString(@"hh\:mm\:ss");
    }
    async Task Contar()
    {
        while(await relogio.WaitForNextTickAsync()){
            if(AvancoAutomatico())StateHasChanged();
            if(segundosDiscurso is >0){
                segundosDiscurso=Math.Max(0,(int)Math.Ceiling((limiteDiscurso-DateTimeOffset.UtcNow).TotalSeconds));
                if(segundosDiscurso==0)await FimDiscurso();
                StateHasChanged();
            }
            if(e is not {Admin:false,Aberto:true} atual || busy)continue;
            AtualizarRelogio();
            StateHasChanged();
            var agora=DateTimeOffset.UtcNow;
            if(Demo || agora<proximaConsulta)continue;
            proximaConsulta=agora.AddSeconds(5);
            try {
                // Apenas sincroniza o prazo. Preserva escolhas ainda não enviadas.
                using var req=new HttpRequestMessage(HttpMethod.Post,Config["Url"]!.TrimEnd('/')+"/rest/v1/rpc/prazo_ceia");
                req.Headers.Add("apikey",Config["Key"]);
                req.Content=JsonContent.Create(new {token=token.Trim()});
                using var res=await Http.SendAsync(req);
                res.EnsureSuccessStatusCode();
                var dados=await res.Content.ReadFromJsonAsync<Prazo>();
                if(!ReferenceEquals(e,atual) || busy)continue;
                if(dados==null){if(gravando.Count>0)continue;await Exit();msg="Acesso vencido. Peça o link da edição atual.";StateHasChanged();continue;}
                e=atual with {Fim=dados.Fim,Aberto=dados.Aberto};
                Sincronizar(res.Headers.Date);
                if(!dados.Aberto){msg="Votação encerrada. Só contam os votos salvos.";StateHasChanged();}
            } catch(HttpRequestException){ /* O banco confere o prazo em cada envio. */ }
              catch(TaskCanceledException){}
              catch(System.Text.Json.JsonException){}
        }
    }
    const string Memorial="Sempre em nossos corações", Infancia="Estrelinhas da ceia", Elenco="Conheça os candidatos";
    string categoriaTexto="",texto="";
    void EscolherTexto(ChangeEventArgs args){
        categoriaTexto=args.Value?.ToString()??"";
        frase=Frase(categoriaTexto,e);
        texto=Descricao(categoriaTexto,e);
        msg="";
    }
    async Task SalvarTexto(bool limpar){
        if(await Gerir("descricao",categoriaTexto,null,limpar?null:texto.Trim())){
            texto=Descricao(categoriaTexto,e);
            msg="Descrição atualizada.";
        }
    }
    bool animar=true;
    string avisoSom="",pendente="";
    int execucao;
    Dictionary<string,string> sons=new();
    readonly Dictionary<string,bool> youtube=new() {["tambores"]=false,["trompetes"]=false};
    static string NomeMp3(string faixa)=>faixa=="tambores"?"Que rufem os tambores!.mp3":"Fanfare Grand Entrance.mp3";
    async Task EscolherSom(string faixa,bool remover=false){
        try{
            var arquivoSom=await JS.InvokeAsync<string>("musicaLocal",faixa,remover);
            if(arquivoSom=="")sons.Remove(faixa);else sons[faixa]=arquivoSom;
            youtube[faixa]=false;
        }catch(JSException){msg="Não consegui abrir o arquivo de áudio.";}
    }
    void PrepararSom(string faixa){
        pendente=faixa;avisoSom="";execucao++;
    }
    async Task Abrir(){
        try{await JS.InvokeVoidAsync("noite.acordar",true);}catch(JSException){}
        abriu=true;
        if(Slides[stage].Title==Elenco)PrepararSom("trompetes");
        else await Efeito("abertura");
    }
    int rodada;
    string Faixa=>Slides[stage].Title==Elenco?"trompetes":"tambores";
    readonly Dictionary<string,int> volume=new() {["tambores"]=80,["trompetes"]=80};
    readonly Dictionary<string,string> escolhasTraje=new();
    string Traje(string nome)=>escolhasTraje.GetValueOrDefault(nome)??e?.Trajes?.GetValueOrDefault(nome)??"capa";
    async Task SalvarTrajes(){
        if(escolhasTraje.Count==0)return;
        var dados=System.Text.Json.JsonSerializer.Serialize(escolhasTraje);
        if(await Gerir("trajes","desfile",null,dados)){
            escolhasTraje.Clear();
            msg="Trajes salvos para o desfile.";
        }
    }
    async Task AjustarVolume(ChangeEventArgs args){
        if(!int.TryParse(args.Value?.ToString(),out var v))return;
        volume[Faixa]=Math.Clamp(v,0,100);
        try{await JS.InvokeVoidAsync("nivelTrilha",volume[Faixa]);}
        catch(JSException){avisoSom="Use o volume do dispositivo.";}
    }
    async Task Controle(string acao){
        if(acao=="stop"){await Parar();avisoSom="Áudio parado.";return;}
        try{
            var existe=await JS.InvokeAsync<bool>("controlarTrilha",acao);
            if(acao=="play"){
                avisoSom="";
                if(!existe)PrepararSom(Faixa);
            }else if(existe)avisoSom="Áudio pausado.";
        }catch(JSException){avisoSom="Não foi possível controlar o áudio.";}
    }
    void Repetir(){rodada++;PrepararSom("trompetes");}
    async Task Parar(){
        execucao++;pendente="";avisoSom="";
        try{await JS.InvokeVoidAsync("pararTrilha");}catch(JSException){}
    }
    async Task SairPalco(){
        LimparCena();await Parar();await Efeito("silencio");
        try{if(chaveTela=="")await JS.InvokeVoidAsync("gala.sair");}catch(JSException){}
        stage=-1;busy=false;automatico=false;intervalo=fimShow=false;pagina=-1;Cartoes.Clear();
        try{await JS.InvokeVoidAsync("noite.acordar",chaveTela!="");}catch(JSException){}
    }
    async Task Pular(){await Parar();await Ouro();}
    async Task Tocar(string faixa,int id){
        string resultado;
        try{resultado=await JS.InvokeAsync<string>("tocarTrilha",faixa,volume[faixa],youtube[faixa]);}
        catch(JSException){resultado="erro";}
        if(execucao!=id)return;
        if(resultado=="erro")avisoSom="Não foi possível reproduzir a faixa. Você pode avançar manualmente ou escolher um arquivo local no painel.";
        else if(faixa=="tambores" && resultado=="fim"){await Ouro();}
        StateHasChanged();
    }
    Evento? palco;
    int destino=-1;
    string premio="";
    static readonly string[] Lados=["E","D"];
    record Meme(string Icone,string Texto);
    record Dupla(Meme Esquerda,Meme Direita);
    static readonly Dictionary<string,Dupla> Frases=new(){
        ["Tô Chegando"]=new(new("🏃","Já tô na rua!"),new("🛁","Só falta o banho")),
        ["Modo Avião"]=new(new("🛸","Tava em outro planeta"),new("😶‍🌫️","Era comigo?")),
        ["Wi-Fi da Ceia"]=new(new("📱","Só mais um vídeo"),new("🪫","Tem carregador?")),
        ["Rei / Rainha dos Cacarecos"]=new(new("📦","Chegou outro!"),new("🛒","Mas o frete era grátis")),
        ["Prato de Ouro"]=new(new("🍗","Só um pedacinho"),new("🍮","Doce vai em outro lugar")),
        ["Desastre Natural"]=new(new("💥","Já tava assim!"),new("🧹","Ninguém viu, né?")),
        ["Detetive da Família"]=new(new("🕵️","Tenho prints"),new("👀","Conta desde o início")),
        ["Papagaio de Ouro"]=new(new("🦜","Resumindo…"),new("🎙️","Áudio de 47 min")),
        ["Capa de Revista - Melhor Pijama"]=new(new("📸","Paparazzi, por favor!"),new("💅","Acordei assim")),
        ["Melhor Risada"]=new(new("🤣","Eu ia ficar sério"),new("🦭","Foca no assunto!")),
        [Memorial]=new(new("🕊️","Sempre presente"),new("🤍","Saudade eterna")),
        [Infancia]=new(new("🧸","Turma da bagunça"),new("🌟","Brilho da ceia")),
        ["Fiscal da Farofa"]=new(new("🧐","Faltou sal"),new("🍽️","Vou provar de novo")),
        ["Sumiu na Louça"]=new(new("🫧","Já volto"),new("🏃","Alguém me chamou?")),
        ["Patrimônio Histórico"]=new(new("📜","Em 1982…"),new("😴","Essa eu já sei!")),
        ["CEO do Sofá"]=new(new("🛋️","Só cinco minutos"),new("💤","Não tô dormindo")),
        ["Influencer da Família"]=new(new("📸","Espera a foto!"),new("🤳","Oi, pessoal!")),
        ["Ministro da Economia"]=new(new("💸","Tem cupom?"),new("🤑","No PIX tem desconto?")),
        [Final]=new(new("👑","Respeita a lenda!"),new("🏆","Já ensaiei o discurso"))
    };
    async Task Avancar(){
        if(destino>=0 || busy || stage+1>=Slides.Count)return;
        destino=stage+1;
        await Efeito("silencio");
        var final=Slides[destino].Title==Final;
        if(Slides[stage].Title==Elenco)await Parar();
        if(animar)await Task.Delay(750);
        Next();
        StateHasChanged();
        if(animar)await Task.Delay(final?2300:1750);
        destino=-1;
        if(Slides[stage].Title==Elenco)PrepararSom("trompetes");
    }
    async Task EnviarFigurinha(string lado){
        if(busy)return;
        var categoria=premio;
        busy=true;
        string imagem;
        try {
            imagem=await JS.InvokeAsync<string>("lerFigurinha","sticker"+lado);
        } catch(JSException){
            msg="Não consegui ler a figurinha. Use uma imagem de até 15 MB ou um GIF de até 120 KB.";
            return;
        } finally {busy=false;}
        await Gerir("figurinha"+lado,categoria,null,imagem);
    }
    record Edicao(long Id,int Ano,DateTimeOffset Criado);
    class Eleitor
    {
        public Guid Id {get;set;}
        public string Nome {get;set;} = "";
        public string Codigo {get;set;} = "";
        public bool Votou {get;set;}
        public bool Ativo {get;set;}=true;
    }

    [Inject] NavigationManager Nav {get;set;} = null!;
    string novo="", pessoa="", homenagem="", crianca="";
    string[] candidatos=[];
    static string[] OrdenarNomes(string[] nomes)=>nomes.OrderBy(n=>n,
        StringComparer.Create(System.Globalization.CultureInfo.GetCultureInfo("pt-BR"),true)).ToArray();
    Guid? copiado;
    ElementReference arquivo;
    bool fotoMemoria=true, fotoCriancas=true;
    bool ExibirRetrato(string[]? grupo) => grupo==null ||
        (grupo==palco!.Memoria ? fotoMemoria : grupo!=palco.Criancas || fotoCriancas);
    async Task GuardarFotos()
    {
        try { await JS.InvokeVoidAsync("localStorage.setItem","ceia.retratos",
            (fotoMemoria?"1":"0")+(fotoCriancas?"1":"0")); }
        catch(JSException){msg="As opções de exibição valem apenas nesta sessão.";}
    }
    Eleitor[] Eleitores => e?.Eleitores ?? [];
    IEnumerable<string> Pessoas => e!.Nomes.Concat(e.Memoria).Concat(e.Criancas)
        .Concat(Eleitores.Select(x=>x.Nome)).Distinct().Order();

    protected override async Task OnAfterRenderAsync(bool firstRender)
    {
        if(pendente!=""){
            var faixa=pendente;
            pendente="";
            _=Tocar(faixa,execucao);
        }
        if(stage>=0 && !simulacao && ReferenceEquals(palco,e) && !Demo){
            var ponto=new Ponto(stage,rapido,abriu);
            if(ultimoPonto!=ponto.ToString()){
                ultimoPonto=ponto.ToString();
                try{await JS.InvokeVoidAsync("noite.marcar",palco!.Ano,ponto);}catch(JSException){}
            }
        }
        if(!firstRender)return;
        try {
            var op=await JS.InvokeAsync<string?>("localStorage.getItem","ceia.retratos");
            if(op?.Length==2){fotoMemoria=op[0]=='1';fotoCriancas=op[1]=='1';}
        }catch(JSException){}
        if(Demo)return;
        string codigo;
        try { codigo=await JS.InvokeAsync<string>("convite"); }
        catch(JSException){return;}
        if(!Guid.TryParseExact(codigo,"D",out _))return;
        token=codigo;
        await Enviar(false);
        StateHasChanged();
    }
    string Link(Eleitor item)=>Nav.BaseUri+"#voto="+item.Codigo;
    async Task Copiar(Eleitor item)
    {
        try {
            await JS.InvokeVoidAsync("navigator.clipboard.writeText",Link(item));
            copiado=item.Id;
        } catch(JSException){msg="Selecione e copie o link manualmente.";}
    }

    async Task<Evento> AdminRpc(string rpc,JsonContent content)
    {
        using var req=new HttpRequestMessage(HttpMethod.Post,Config["Url"]!.TrimEnd('/')+"/rest/v1/rpc/"+rpc);
        req.Headers.Add("apikey",Config["Key"]);
        req.Content=content;
        using var res=await Http.SendAsync(req);
        res.EnsureSuccessStatusCode();
        return await res.Content.ReadFromJsonAsync<Evento>() ?? throw new InvalidOperationException();
    }
    async Task<bool> Gerir(string acao,string nome,Guid? alvo=null,string? imagem=null)
    {
        if(busy || e?.Admin!=true)return false;
        busy=true;copiado=null;
        try{
            e=await AdminRpc("gerir_ceia",JsonContent.Create(new {token=token.Trim(),acao,alvo,pessoa=nome.Trim(),imagem}));
            msg=acao.StartsWith("figurinha")?"Figurinha atualizada.":acao=="foto"?"Foto atualizada.":"Cadastro atualizado.";
            if(acao=="criar")novo="";
            if(acao=="memoria")homenagem="";
            if(acao=="criancas")crianca="";
            return true;
        } catch {msg="Não foi possível salvar. Confira os dados e a conexão.";return false;}
        finally{busy=false;}
    }
    Task Criar()=>Gerir("criar",novo);
    async Task Desativar(Eleitor item)
    {
        try{
            if(await JS.InvokeAsync<bool>("confirm",$"Desativar o token e o link de {item.Nome}? A lista de candidatos e os votos já registrados serão preservados."))
                await Gerir("desativar",item.Nome,item.Id);
        }catch(JSException){msg="Não foi possível confirmar a desativação.";}
    }
    async Task Renovar(Eleitor item)
    {
        try {
            if(await JS.InvokeAsync<bool>("confirm","Invalidar os códigos antigos de "+item.Nome+"? O voto será mantido."))
                await Gerir("renovar",item.Nome,item.Id);
        } catch(JSException){msg="Não foi possível confirmar a renovação.";}
    }
    async Task Foto()
    {
        var nome=pessoa;
        try{
            var imagem=await JS.InvokeAsync<string>("retrato",arquivo);
            await Gerir("foto",nome,null,imagem);
        }catch(JSException){msg="Escolha um JPEG, PNG ou WebP de até 15 MB.";}
    }
    async Task Rever(long id,bool album=false)
    {
        busy=true;
        try{
            var dados=await AdminRpc("rever_ceia",JsonContent.Create(new {token=token.Trim(),edicao=id}));
            if(album)await AbrirAlbum(dados);else Start(dados);
        }
        catch{msg="Não foi possível abrir esta edição.";}
        finally{busy=false;}
    }
    async Task Baixar(Edicao h)
    {
        busy=true;
        try{
            var d=await AdminRpc("rever_ceia",JsonContent.Create(new {token=token.Trim(),edicao=h.Id}));
            await JS.InvokeVoidAsync("baixar", $"Copa-{h.Ano}-{h.Id}.json",
                new {h.Id,h.Criado,d.Ano,d.Fim,d.Categorias,d.Memoria,d.Criancas,d.Placar,d.Fotos,d.Figurinhas,d.Descricoes,d.Trajes,d.Nomes});
        }catch{msg="Não foi possível baixar esta edição.";}
        finally{busy=false;}
    }
}
