# Copa da Ceia

Blazor WebAssembly em .NET 10. Rode `dotnet run` com o SDK 10 e os pacotes restaurados. Com Url vazia, o ensaio é local e não persiste votos. O placar do ensaio é ilustrativo.

## Atualizar a edição de 2026

Execute no Windows a partir da pasta do projeto.

```powershell
powershell -ExecutionPolicy Bypass -File .\Publicar.ps1
```

Mantenha o projeto atual. O script lê o CSV privado, associa nomes pelos hashes dos 25 códigos e copia a migração para o SQL Editor do Supabase. Cole em uma consulta nova, execute e aguarde Success. Volte ao terminal e pressione Enter. O script valida a versão da API antes de enviar a branch main para o GitHub. Não execute o antigo instalar.sql novamente.

A migração mantém a data e as permissões atuais. ceia.antes_v3 conserva as cédulas originais. As escolhas antigas de Thiago passam para Thiago Guinho. Tiago Penguim entra como candidato e eleitor. A escolha direta de campeão sai das cédulas ativas. Cada vitória em uma categoria vale um ponto para cada líder empatado. O último slide mostra todos os campeões com a maior pontuação.

## Usar o painel

- Em Eleitores, abra um nome para copiar o link, alterar o vínculo ou renovar o token. Renovar invalida também o código do CSV e preserva a cédula. O CSV original não acompanha novos cadastros. Um novo eleitor recebe direito a voto. A lista de candidatos continua independente.
- Cada link contém uma credencial individual. Envie em particular. O navegador retira o fragmento após a leitura. O banco guarda o código compartilhável na tabela privada ceia.acesso para o administrador poder copiá-lo novamente. Proteja o acesso mestre e troque a senha inicial por uma longa e exclusiva.
- Em Fotos da premiação, selecione a pessoa e escolha um JPEG, PNG ou WebP de até 15 MB. O navegador recorta o centro e envia um JPEG quadrado de 420 pixels. Os retratos usam o nome como vínculo e ficam disponíveis no painel e na cerimônia.
- Atualize o painel depois do encerramento. O Supabase registra em ceia.historico a edição, categorias, resultados, homenagens e fotos. O arquivo não inclui tokens nem votos individuais. Se o resultado ou as fotos mudarem, a versão anterior é mantida. Em Histórico da Copa, reveja a apresentação ou baixe uma cópia JSON. Guarde o arquivo em local privado.
- Antes de iniciar um novo ano, confira a apresentação arquivada, baixe o JSON e faça backup do banco. A versão atual administra uma edição ativa. Uma nova edição exige uma migração própria para iniciar o novo ano com cédulas limpas, mantendo ceia.historico.

## Publicar

No GitHub, selecione Settings → Pages → Build and deployment → GitHub Actions. Para repositório vazio com origin configurado, use `git push -u origin main`. Se houver histórico remoto, integre-o primeiro. Acompanhe Actions e acesse https://saskkuat.github.io/CopaCeia/ após o deploy.

## Conferir antes da festa

Em um projeto de teste envie duas cédulas diferentes com o mesmo código. Entre novamente e confira se só a última ficou registrada. Teste outro código, desative as parciais e antecipe o prazo para o passado. Confirme que o servidor recusa alterações e que só o administrador vê o placar final. Atualize o painel antes de projetar. A apresentação mantém o placar carregado e revela todos os empatados. Uma parcial já carregada pode continuar visível até atualizar a página.