# Copa da Ceia

Blazor WebAssembly em .NET 10. Rode `dotnet run` com o SDK 10 e os pacotes restaurados. Com Url vazia, o ensaio é local e não persiste votos. O placar do ensaio é ilustrativo.

## Atualizar a edição de 2026

Execute no Windows a partir da pasta do projeto.

```powershell
powershell -ExecutionPolicy Bypass -File .\Publicar.ps1
```

Mantenha o projeto atual. Se a versão do banco for anterior a 9, cole o SQL copiado pelo script em uma nova consulta no Supabase e clique em Run. Após Success, volte ao terminal e pressione Enter. Não execute o antigo instalar.sql.

## Antes da festa

- Em Eleitores, confira os nomes vinculados. O sistema compara o nome do eleitor ao do candidato, ignorando maiúsculas e espaços nas extremidades. Uma escolha em si mesmo deixa de contar e fica pendente para correção. Cada eleitor precisa de um token individual. Desativar o acesso mantém a candidatura.
- Todos os eleitores com token válido podem ver as fotos dos candidatos enquanto a votação está aberta. Retratos exclusivos das homenagens não são enviados na cédula.
- Proteja o token mestre. Ele permite consultar resultados e alterar ou restaurar uma edição inteira. Mantenha os links individuais em privado.
- No notebook, abra o painel e entre em Ensaiar com resultados fictícios. O ensaio usa nomes, fotos, trajes e músicas da edição, sem enviar votos ou gravar vencedores. O placar real fica bloqueado até o encerramento. Depois, só o mestre consulta totais. A aplicação nunca devolve as escolhas individuais. Para substituir o voto, preencha a cédula inteira novamente.
- No notebook conectado à TV, clique em Ativar controle remoto. Entre em tela cheia com F11. Deixe a aba ativa. No celular abra https://saskkuat.github.io/CopaCeia/controle.html e informe o código da tela e o token mestre. Ambos precisam de internet. A sessão dura quatro horas e um novo pareamento substitui o celular anterior.
- Escolha no celular entre o pódio e só o vencedor. O formato continua nas próximas categorias até você trocar. Depois da revelação do ouro, a troca vale para a próxima categoria.
- Para a TV, conecte o notebook por HDMI e selecione a TV como saída de áudio. Clique em ⛶ para usar tela cheia. Use os botões da página para conduzir a apresentação. A abertura toca sinos e o pódio usa uma fanfarra curta. O volume dos efeitos é ajustável antes de iniciar.

## Na cerimônia

Depois do prazo, inicie a premiação novamente para buscar o placar final. Uma sessão já iniciada mantém os dados do momento em que foi aberta.

Revele os lugares manualmente, do bronze ao ouro. Pessoas empatadas dividem o mesmo degrau. A Lenda da Ceia é calculada pelo número de categorias vencidas. A entrega do primeiro lugar toca os aplausos. Iniciar o discurso interrompe o som e abre 30 segundos de fala, com sinal musical ao terminar. No final, os créditos podem ser revistos manualmente. Baixe os dois PNGs pelo painel ou pelos créditos. Um reúne todos os participantes com votos recebidos e vitórias. O outro destaca a Lenda da Ceia entre os premiados. As imagens de ensaio são identificadas.

## Preservar os resultados

O histórico registra versões da edição encerrada, incluindo fotos e placares. O JSON baixado em Histórico é uma recordação da apresentação, sem tokens nem cédulas individuais.

Em Backup, restauração e nova edição, crie cópias privadas no próprio Supabase. Elas contêm a edição ativa, cédulas, links, fotos, trajes e figurinhas. A restauração substitui esses dados e preserva o mestre, os arquivos históricos e as outras cópias. Uma cópia de segurança é criada antes de restaurar ou abrir outro ano. Esses backups não protegem contra a perda do projeto Supabase inteiro.

Só crie a próxima edição após encerrar a atual. Candidatos, eleitores, configurações e fotos continuam disponíveis. Os códigos antigos deixam de funcionar e as cédulas começam vazias. Distribua os novos links. A partir de 2027 são incluídas seis categorias adicionais e o histórico do troféu itinerante. Não é necessário alterar o código a cada ano.

## Publicar

No GitHub, selecione Settings → Pages → Build and deployment → GitHub Actions. Para repositório vazio com origin configurado, use `git push -u origin main`. Se houver histórico remoto, integre-o primeiro. Acompanhe Actions e acesse https://saskkuat.github.io/CopaCeia/ após o deploy.
