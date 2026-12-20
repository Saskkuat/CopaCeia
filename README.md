# Copa da Ceia

Blazor WebAssembly em .NET 10. Rode `dotnet run` com o SDK 10 e os pacotes restaurados. Com Url vazia, o ensaio é local e não persiste votos. O placar do ensaio é ilustrativo.

## Preparar a votação

1. Crie um projeto Supabase dedicado. No SQL Editor rode setup.sql uma única vez. Depois rode o conteúdo de admin.private.sql localmente no editor do Supabase. Esse arquivo fica fora do Git. Em outra instalação, use o comando abaixo com uma senha longa e exclusiva no lugar do marcador.

```sql
insert into ceia.acesso(chave,admin)
values(sha256(convert_to('SUBSTITUA','UTF8')),true);
```

2. Personalize os dados pelo SQL Editor antes do primeiro voto. Use nomes e categorias únicos, sem valores vazios, e mantenha o campeão por último. Para editar as categorias veja a lista em setup.sql. Para omitir uma homenagem deixe seu array vazio. Para esconder parciais e impedir a cerimônia antecipada, mude ambos os booleanos para false.

```sql
update ceia.evento set fim='2026-12-24 20:00-03',
 nomes=array['Ana','Beto','Clara'],
 memoria=array['Vó Rosa'], criancas=array['Leo'],
 parcial=true, antecipado=true where id=1;
```

3. Gere a quantidade desejada de tokens trocando 20 abaixo. Cada execução cria novos acessos. Salve a lista em privado e envie um código diferente a cada pessoa. O banco guarda só o hash do código. Quem receber uma cópia pode editar a mesma cédula. O dono do banco pode consultar os votos diretamente.

```sql
with lista as materialized (
 select gen_random_uuid()::text codigo from generate_series(1,20)
), criados as (
 insert into ceia.acesso(chave) select sha256(convert_to(codigo,'UTF8')) from lista
)
select codigo from lista;
```

4. Em wwwroot/appsettings.json coloque a URL do projeto em Url e a chave pública sb_publishable_ em Key. Nunca inclua service_role, chave secreta ou token de votação. Antes do evento troque a senha inicial por uma aleatória longa e configure limitação de tentativas no serviço se houver exposição pública. A função não limita tentativas.

## Publicar

No GitHub, selecione Settings → Pages → Build and deployment → GitHub Actions. Para repositório vazio com origin configurado, use `git push -u origin main`. Se houver histórico remoto, integre-o primeiro. Acompanhe Actions e acesse https://saskkuat.github.io/CopaCeia/ após o deploy.

## Conferir antes da festa

Em um projeto de teste envie duas cédulas diferentes com o mesmo código. Entre novamente e confira se só a última ficou registrada. Teste outro código, desative as parciais e antecipe o prazo para o passado. Confirme que o servidor recusa alterações e que só o administrador vê o placar final. Atualize o painel antes de projetar. A apresentação mantém o placar carregado e revela todos os empatados. Uma parcial já carregada pode continuar visível até atualizar a página.
