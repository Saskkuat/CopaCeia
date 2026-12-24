using Microsoft.JSInterop;
using System.Net.Http.Json;

namespace CopaCeia;

public partial class App
{
    record Copia(long Id,int Ano,DateTimeOffset Criado,string Motivo);
    record Campeoes(int Ano,string[]? Nomes);
    record Prazo(DateTimeOffset Fim,bool Aberto);
    record Lugar(int Posicao,string[] Nomes,int Total);
    static Lugar[] Podio(Evento d,string categoria)=>d.Placar
        .Where(x=>x.Categoria==categoria && x.Total>0)
        .GroupBy(x=>x.Total).OrderByDescending(g=>g.Key).Take(3)
        .Select((g,i)=>new Lugar(i+1,OrdenarNomes(g.Select(x=>x.Nome).ToArray()),g.Key)).ToArray();
    int exibidos;
    bool simulacao, palmas,manualCreditos;
    int numeroPalmas, rodadaCreditos;
    int? segundosDiscurso;
    DateTimeOffset limiteDiscurso;
    string recado="",adminStatus="";
    DateTime novaData;
    int intensidade=75;
    string Selo=>simulacao?"ENSAIO":"PREMIAÇÃO";

    static Evento Simular(Evento d){
        var linhas=new List<Linha>();
        var n=d.Nomes.Length;
        for(int i=0;i<d.Categorias.Length;i++)
            for(int j=0;j<Math.Min(3,n);j++)
                linhas.Add(new(d.Categorias[i],d.Nomes[((i==0?0:i-1)+j)%n],9-3*j));
        var ensaio=d with{Placar=linhas.ToArray()};
        foreach(var par in Trofeus(ensaio))linhas.Add(new(Final,par.Key,par.Value));
        return ensaio with{Placar=linhas.ToArray()};
    }
    async Task Oficial(){
        if(!Demo){
            var antes=e;
            await Enviar(false);
            if(e==null || ReferenceEquals(antes,e) || !e.Show || e.Aberto)return;
        }
        Start(e!,Demo);
    }
    async Task Efeito(string nome){
        try{await JS.InvokeVoidAsync("gala.efeito",nome,intensidade);}
        catch(JSException){recado="Som indisponível neste navegador.";}
    }
    async Task Tela(){
        try{await JS.InvokeVoidAsync("gala.tela");}
        catch(JSException){recado="Use F11 para alternar a tela cheia.";}
    }
    async Task MostrarLugar(){
        if(busy||destino>=0)return;
        var qtd=Lugares(palco!,Slides[stage].Title).Length;
        if(exibidos+1<qtd){exibidos++;await Efeito("podio");}
        else if(qtd==0){reveal=true;}
        else {await Efeito("silencio");Reveal();}
    }
    async Task Ouro(){
        reveal=true;busy=false;palmas=true;
        var id=++numeroPalmas;
        StateHasChanged();
        await Efeito("aplausos");
        _=OcultarPalmas(id);
    }
    async Task OcultarPalmas(int id){
        await Task.Delay(4800);
        if(numeroPalmas==id){palmas=false;StateHasChanged();}
    }
    async Task Discurso(){
        segundosDiscurso=30;
        limiteDiscurso=DateTimeOffset.UtcNow.AddSeconds(30);
        numeroPalmas++;palmas=false;
        await Efeito("silencio");
    }
    async Task FimDiscurso(){
        segundosDiscurso=0;
        StateHasChanged();
        await Efeito("fim");
    }
    void LimparCena(){
        segundosDiscurso=null;numeroPalmas++;palmas=false;exibidos=0;
        recado="";manualCreditos=false;
    }
    static object[] Participantes(Evento d,bool todos){
            var ganhos=Trofeus(d);
            var nomes=todos?OrdenarNomes(d.Nomes):ganhos.OrderByDescending(x=>x.Value).ThenBy(x=>x.Key).Select(x=>x.Key).ToArray();
            var lista=nomes.Select(n=>new {nome=n,total=ganhos.GetValueOrDefault(n),foto=d.Fotos?.GetValueOrDefault(n),
                 votos=d.Placar.Where(x=>x.Nome==n && d.Categorias.Contains(x.Categoria)).Sum(x=>x.Total),
                 categorias=d.Categorias.Where(c=>Podio(d,c).FirstOrDefault()?.Nomes.Contains(n)==true).ToArray()}).ToArray();
            return lista;
    }
    async Task FotoOficial(Evento d,bool simulado=false,bool todos=false){
        if(!simulado && (d.Aberto || !d.Admin))return;
        try{
            var lista=Participantes(d,todos);
            if(lista.Length==0){adminStatus=recado="Ainda não há vencedores.";return;}
            await JS.InvokeVoidAsync("gala.foto",d.Ano,simulado?"ENSAIO":"",lista,todos);
            adminStatus=recado="Foto oficial gerada em PNG.";
        }catch(JSException){adminStatus=recado="Não foi possível gerar a foto.";}
    }
    async Task Administrar(string acao,Copia? copia=null){
        if(busy||e?.Admin!=true)return;
        busy=true;
        try{
            if(acao!="backup"){
                var textoConfirmar=acao=="nova"
                 ?$"Arquivar {e.Ano} e abrir {e.Ano+1}? A nova votação começará sem votos e com novos links."
                 :$"Restaurar a cópia de {copia!.Ano} de {copia.Criado.ToOffset(TimeSpan.FromHours(-3)):dd/MM HH:mm}? Os votos, links, prazo e cadastros atuais serão substituídos.";
                if(!await JS.InvokeAsync<bool>("confirm",textoConfirmar+" Uma cópia automática será criada antes da troca."))return;
            }
            DateTimeOffset? prazo=acao=="nova"?new DateTimeOffset(DateTime.SpecifyKind(novaData,DateTimeKind.Unspecified),TimeSpan.FromHours(-3)):null;
            e=await AdminRpc("edicao_ceia",JsonContent.Create(new {token=token.Trim(),acao,ano_atual=e.Ano,copia=copia?.Id,prazo}));
            fimLocal=e.Fim.ToOffset(TimeSpan.FromHours(-3)).DateTime;
            novaData=new(e.Ano+1,12,24,20,0,0);
            escolhasTraje.Clear();copiado=null;pessoa=texto=categoriaTexto=premio=novo=msg="";
            adminStatus=acao switch{"backup"=>"Cópia salva no Supabase.","nova"=>$"Edição {e.Ano} aberta. Distribua os novos links.",_=>"Cópia restaurada. Confira o prazo e os links."};
        }catch{adminStatus="A operação não foi confirmada. Atualize o painel e confira a edição e o prazo.";}
        finally{busy=false;}
    }
}