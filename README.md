# Copa da Ceia

Blazor WebAssembly em .NET 10. Rode `dotnet run` com o SDK 10 e os pacotes restaurados. Com Url vazia, o ensaio é local e não persiste votos. O placar do ensaio é ilustrativo.

## Atualizar a edição de 2026

Execute no Windows a partir da pasta do projeto.

```powershell
powershell -ExecutionPolicy Bypass -File .\Publicar.ps1
```

Mantenha o projeto atual. Se a versão do banco for anterior a 11, cole o SQL copiado pelo script em uma nova consulta no Supabase e clique em Run. Após Success, volte ao terminal e pressione Enter. Não execute o antigo instalar.sql.

## Roteiro de 2026

1. Durante a noite, abra **Memórias da Ceia** com o token mestre no celular. Escreva uma legenda opcional antes de escolher o arquivo. A seleção envia uma foto por vez. Aceita até 24 imagens JPG, PNG ou WebP de até 15 MB cada. O navegador reduz o tamanho sem recortar o enquadramento. Guarde os originais. Peça autorização às pessoas retratadas. A cédula não recebe o álbum. Excluir do álbum atual mantém as cópias e edições já arquivadas.
2. Edite a mensagem de despedida no álbum e as piadas em **Descrições e frases engraçadas**. Cada categoria sorteia uma das duas frases sugeridas ao entrar em cena pela primeira vez. Uma frase salva pelo mestre substitui o sorteio. A Lenda tem uma frase própria.
3. No notebook, faça o **Teste técnico** e confira o som da TV. O teste toca aplausos, verifica a conexão com o banco, decodifica imagens e áudios e tenta manter a tela ativa. Confira também a suspensão do sistema e mantenha o notebook na tomada.
4. Após o prazo, atualize o painel e escolha **Preparar cópia offline**. Use o navegador normal em um notebook particular. Repita se mudar o álbum, o placar ou as configurações. A cópia local é protegida pelo token mestre, exclui as cédulas e os convites e inclui os MP3 do site. Substituições temporárias e vídeos externos ficam fora. Não compartilhe o navegador. Uma cópia já baixada continua acessível se o prazo for reaberto. Apague-a no painel se necessário.
5. Teste a recuperação antes de projetar a tela. Desconecte a rede, reabra o mesmo endereço no mesmo perfil, digite o mestre e escolha **Retomar apresentação**. A cena reaparece antes da revelação, para evitar spoilers. O ensaio não muda o ponto de retomada. Sem rede use os botões do notebook. O controle pelo celular exige conexão. Limpar dados do navegador ou perder o armazenamento local remove a cópia.
6. Ao reconectar, faça o pareamento abaixo. O celular mostra conexão, tempo total desde o início (inclui intervalos), próxima cena e efeitos. O intervalo interrompe a trilha e volta à cena atual. Voltar uma cena reinicia a revelação. Cortar todo o som também cancela o rufar sem entregar o vencedor. Os comandos dependem da latência da rede.
7. A Lenda ganha coroa e fogos dourados, inclusive em empate. Nos créditos, escolha **Memórias da Ceia** para percorrer fotos, homenagens, vencedores e montagens oficiais. As colagens agrupam até quatro fotos da mesma seção e avançam a cada sete segundos. As duas montagens oficiais ocupam uma tela cada. Pause, continue ou avance pelo celular ou pelo notebook. Voltar pausa a sequência. Na mensagem da família, escolha **Fechar cortinas**. Também é possível fechar diretamente nos créditos. O histórico permite rever as memórias de edições anteriores.

O banco cria uma cópia de encerramento por edição e prazo. Com pg_cron habilitado e permissão de agendamento, verifica a cada minuto. Caso contrário, grava no primeiro acesso à votação ou ao painel após o prazo. Verifique em **Backup, restauração e nova edição**. Se adicionar fotos depois, faça outra cópia manual. O álbum da nova edição começa vazio.

## Ideias de cerimônia reservadas para edições futuras

- **Suspense surpresa** permitiria ao apresentador prolongar os tambores até decidir revelar o prêmio.
- **Estatísticas da noite** apresentariam curiosidades antes da Lenda, sem entregar o resultado.
- **Conquistas especiais** premiariam a vitória mais apertada, o maior número de categorias com votos e a maior coleção de troféus.

## Voto por categoria

A escolha por nome ou foto salva apenas aquela categoria. Aguarde o ✓ antes de sair. Todas são opcionais. Para remover uma escolha, selecione **Retirar voto desta categoria**. Se a conexão falhar, use **Tentar novamente**. O banco confere o prazo em cada envio.

Use o mesmo link e o mesmo perfil do navegador para rever os nomes selecionados a partir da versão 11. Uma chave aleatória local permite reconhecer esse navegador. Votos anteriores, feitos em outro navegador ou com a chave local apagada aparecem como **Já votou**. Eles continuam contando até uma troca ou retirada. O link sozinho permite editar a cédula, então mantenha-o privado. O painel marca como votante quem registrou pelo menos uma escolha.

## Antes da festa

- Em Eleitores, confira os nomes vinculados. O sistema compara o nome do eleitor ao do candidato, ignorando maiúsculas e espaços nas extremidades. Uma escolha em si mesmo deixa de contar e fica pendente para correção. Cada eleitor precisa de um token individual. Desativar o acesso mantém a candidatura.
- Todos os eleitores com token válido podem ver as fotos dos candidatos enquanto a votação está aberta. Retratos exclusivos das homenagens não são enviados na cédula.
- Proteja o token mestre. Ele permite consultar resultados e alterar ou restaurar uma edição inteira. Mantenha os links individuais em privado.
- No notebook, abra o painel e entre em Ensaiar com resultados fictícios. O ensaio usa nomes, fotos, trajes e músicas da edição, sem enviar votos ou gravar vencedores. O placar real fica bloqueado até o encerramento. Depois, só o mestre consulta totais. O painel mestre não exibe as escolhas individuais.
- No notebook conectado à TV, clique em Ativar controle remoto. Esse clique solicita tela cheia. Se o navegador bloquear, use F11 ou ⛶. Deixe a aba ativa. No celular abra https://saskkuat.github.io/CopaCeia/controle.html?v=memorias2 e informe o código da tela e o token mestre. Ambos precisam de internet. A sessão dura quatro horas e um novo pareamento substitui o celular anterior.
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
