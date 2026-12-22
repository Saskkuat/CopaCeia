-- Somente no banco descartável do CI.
begin;
do $$
declare r jsonb; id_backup bigint; cedula jsonb; rejeitado boolean:=false;
begin
 if exists(select from ceia.acesso) then raise exception 'O teste exige um banco vazio'; end if;
 update ceia.evento set fim=now()+interval '1 day',nomes=array['Ana','Bia'];
 insert into ceia.acesso(chave,nome,admin) values
 (sha256(convert_to('teste-mestre','UTF8')),'Admin',true),
 (sha256(convert_to('teste-eleitor','UTF8')),'Ana',false);
 insert into ceia.fotos values('Bia','foto-de-teste'),('Homenagem','privada');
 r:=public.copa('teste-eleitor',null);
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
 perform public.copa('teste-eleitor',cedula);
 perform public.definir_fim('teste-mestre',now()-interval '1 minute');
 r:=public.edicao_ceia('teste-mestre','backup',2026,null,null);
 id_backup:=(r#>>'{copias,0,id}')::bigint;
 if id_backup is null or jsonb_array_length(r->'categorias')<>10 then raise exception 'Backup ausente'; end if;
 r:=public.edicao_ceia('teste-mestre','nova',2026,null,'2027-12-24 20:00-03');
 if jsonb_array_length(r->'categorias')<>16 or (r#>>'{lendas,0,nomes,0}') is distinct from 'Bia'
    or r->'placar'<>'[]'::jsonb or public.prazo_ceia('teste-eleitor') is not null then
  raise exception 'Nova edição incorreta'; end if;
 r:=public.edicao_ceia('teste-mestre','restaurar',2027,id_backup,null);
 if (r->>'ano')::int<>2026 or (public.copa('teste-eleitor',null)->'votos') is distinct from cedula
    or jsonb_array_length(r->'historico')<1 then raise exception 'Restauração incompleta'; end if;
end $$;
rollback;
