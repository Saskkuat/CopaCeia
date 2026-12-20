using Microsoft.AspNetCore.Components;
using Microsoft.JSInterop;
using System.Net.Http.Json;

namespace CopaCeia;

public partial class App
{
    const string Final = "Campeão da Ceia";
    Evento? palco;
    record Edicao(long Id,int Ano,DateTimeOffset Criado);
    class Eleitor
    {
        public Guid Id {get;set;}
        public string Nome {get;set;} = "";
        public string Codigo {get;set;} = "";
        public bool Votou {get;set;}
    }

    [Inject] NavigationManager Nav {get;set;} = null!;
    string novo="", pessoa="";
    Guid? copiado;
    ElementReference arquivo;
    Eleitor[] Eleitores => e?.Eleitores ?? [];
    IEnumerable<string> Pessoas => e!.Nomes.Concat(e.Memoria).Concat(e.Criancas)
        .Concat(Eleitores.Select(x=>x.Nome)).Distinct().Order();

    protected override async Task OnAfterRenderAsync(bool firstRender)
    {
        if(!firstRender || Demo)return;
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
    async Task Gerir(string acao,string nome,Guid? alvo=null,string? imagem=null)
    {
        if(busy || e?.Admin!=true)return;
        busy=true;copiado=null;
        try{
            e=await AdminRpc("gerir_ceia",JsonContent.Create(new {token=token.Trim(),acao,alvo,pessoa=nome.Trim(),imagem}));
            msg=acao=="foto"?"Foto atualizada.":"Cadastro atualizado.";
            if(acao=="criar")novo="";
        } catch {msg="Não foi possível salvar. Confira o nome, possíveis duplicatas e a conexão.";}
        finally{busy=false;}
    }
    Task Criar()=>Gerir("criar",novo);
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
    async Task Rever(long id)
    {
        busy=true;
        try{Start(await AdminRpc("rever_ceia",JsonContent.Create(new {token=token.Trim(),edicao=id})));}
        catch{msg="Não foi possível abrir esta edição.";}
        finally{busy=false;}
    }
    async Task Baixar(Edicao h)
    {
        busy=true;
        try{
            var d=await AdminRpc("rever_ceia",JsonContent.Create(new {token=token.Trim(),edicao=h.Id}));
            await JS.InvokeVoidAsync("baixar", $"Copa-{h.Ano}-{h.Id}.json",
                new {h.Id,h.Criado,d.Ano,d.Fim,d.Categorias,d.Memoria,d.Criancas,d.Placar,d.Fotos});
        }catch{msg="Não foi possível baixar esta edição.";}
        finally{busy=false;}
    }
}
