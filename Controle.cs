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
    string Passo=>$"{sequencia}-{stage}-{destino}-{abriu}-{busy}-{exibidos}-{reveal}-{rapido}-{simulacao}-{e?.Ano}";
    Dictionary<string,string> Comandos(){
        var c=new Dictionary<string,string>();
        if(destino>=0 || e?.Admin!=true)return c;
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
                if(s.Title==Festa)c["creditos"]="Reiniciar créditos";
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
                var titulo=stage<0?"Painel":!abriu?"Cortinas":Titulo(Slides[stage].Title);
                var r=await Transmitir("tela",chave,new {passo,comandos,titulo,rapido,
                    selo=stage<0?"":Selo,tempo=segundosDiscurso,
                    volume=stage<0?0:volume[Faixa],
                    indice=stage+1,total=Slides.Count},ct);
                if(ct.IsCancellationRequested)return;
                var info=r.Pareado?"Celular conectado":"Aguardando celular";
                if(info!=statusTela){statusTela=info;StateHasChanged();}
                if(passo==Passo && r.Comando is string cmd && comandos.ContainsKey(cmd)){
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
}
