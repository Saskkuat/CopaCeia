-- Somente no banco descartável do CI.
begin;
do $$
declare r jsonb; id_backup bigint; cedula jsonb; rejeitado boolean:=false;
 tela jsonb; remoto jsonb; passo jsonb:='{"passo":"1","comandos":{"abrir":"Bora lá"}}';
begin
 if exists(select from ceia.acesso) then raise exception 'O teste exige um banco vazio'; end if;
 update ceia.evento set fim=now()+interval '1 day',nomes=array['Ana','Bia'];
 insert into ceia.acesso(chave,nome,admin) values
 (sha256(convert_to('teste-mestre','UTF8')),'Admin',true),
 (sha256(convert_to('teste-eleitor','UTF8')),'Ana',false);
 insert into ceia.fotos values('Bia','foto-de-teste'),('Homenagem','privada');
 perform public.gerir_ceia('teste-mestre','frase',null,'Modo Avião','Acorda!');
 r:=public.gerir_ceia('teste-mestre','lembranca',null,'Ceia','data:image/jpeg;base64,AA==');
 if r#>>'{album,0,legenda}' is distinct from 'Ceia' or r#>>'{frases,Modo Avião}' is distinct from 'Acorda!' then raise exception 'Álbum ou frase'; end if;
 r:=public.copa('teste-eleitor',null);
 if r ? 'album' or r ? 'frases' then raise exception 'Dados da festa na cédula'; end if;
 if r->'nomes'<>'["Bia"]'::jsonb or r->'fotos'<>'{"Bia":"foto-de-teste"}'::jsonb or r->'placar'<>'[]'::jsonb then
  raise exception 'Opções incorretas'; end if;
 select jsonb_object_agg(c,'Ana'::text) into cedula from ceia.evento cross join lateral unnest(categorias) t(c);
 begin
  perform public.copa('teste-eleitor',cedula);
 exception when others then
  if sqlerrm<>'Cédula inválida' then raise; end if;
  rejeitado:=true;
 end;
 if not rejeitado then raise exception 'Autovoto aceito'; end if;
 select jsonb_object_agg(c,'Bia'::text) into cedula from ceia.evento cross join lateral unnest(categorias) t(c);
 r:=public.copa('teste-eleitor',cedula);
 if r->'votos'<>'{}'::jsonb or not (r->>'votou')::boolean then raise exception 'Sigilo da cédula'; end if;
 r:=public.copa('teste-mestre',null);
 if r->'placar'<>'[]'::jsonb or (r->>'mostrar')::boolean or (r->>'show')::boolean or (r#>'{eleitores,0}') ? 'votos'
 then raise exception 'Prévia ou voto individual disponível'; end if;
 tela:=public.palco_ceia('criar','teste-mestre','{}');
 remoto:=public.palco_ceia('parear','teste-mestre',jsonb_build_object('codigo',tela->>'codigo'));
 perform public.palco_ceia('tela',tela->>'chave',passo);
 perform public.palco_ceia('enviar',remoto->>'chave','{"passo":"1","comando":"abrir"}');
 r:=public.palco_ceia('tela',tela->>'chave',passo);
 if r->>'comando' is distinct from 'abrir' then raise exception 'Comando não entregue'; end if;
 r:=public.palco_ceia('tela',tela->>'chave',passo);
 if r->>'comando' is not null then raise exception 'Comando duplicado'; end if;
 passo:=jsonb_set(passo,'{comandos,emergencia}','"Cortar som"');
 perform public.palco_ceia('tela',tela->>'chave',passo);
 perform public.palco_ceia('enviar',remoto->>'chave','{"passo":"1","comando":"abrir"}');
 perform public.palco_ceia('enviar',remoto->>'chave','{"passo":"0","comando":"emergencia"}');
 r:=public.palco_ceia('tela',tela->>'chave',passo);
 if r->>'comando' is distinct from 'emergencia' then raise exception 'Corte de som sem prioridade'; end if;
 perform public.palco_ceia('fechar',tela->>'chave','{}');
 perform public.definir_fim('teste-mestre',now()-interval '1 minute');
 r:=public.copa('teste-eleitor',null);
 if r->'placar'<>'[]'::jsonb or r->'votos'<>'{}'::jsonb then raise exception 'Quebra de sigilo após encerrar'; end if;
 if (select count(*) from ceia.copias where motivo like 'Encerramento %')<>1 then raise exception 'Cópia automática ausente ou duplicada'; end if;
 r:=public.edicao_ceia('teste-mestre','backup',2026,null,null);
 id_backup:=(r#>>'{copias,0,id}')::bigint;
 if id_backup is null or jsonb_array_length(r->'categorias')<>10 then raise exception 'Backup ausente'; end if;
 r:=public.edicao_ceia('teste-mestre','nova',2026,null,'2027-12-24 20:00-03');
 if r->'album'<>'[]'::jsonb or jsonb_array_length(r->'categorias')<>16 or (r#>>'{lendas,0,nomes,0}') is distinct from 'Bia'
    or r->'placar'<>'[]'::jsonb or public.prazo_ceia('teste-eleitor') is not null then
  raise exception 'Nova edição incorreta'; end if;
 r:=public.edicao_ceia('teste-mestre','restaurar',2027,id_backup,null);
 if jsonb_array_length(r->'album')<>1 or (r->>'ano')::int<>2026 or (select votos from ceia.acesso where not admin) is distinct from cedula
    or jsonb_array_length(r->'placar')<>11
    or jsonb_array_length(r->'historico')<1 then raise exception 'Restauração incompleta'; end if;
end $$;
rollback;
