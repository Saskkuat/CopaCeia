create schema if not exists ceia;
revoke all on schema ceia from public,anon,authenticated;
create table if not exists ceia.evento(
 id int primary key check(id=1),
 fim timestamptz not null,
 parcial boolean not null default false,
 antecipado boolean not null default true,
 categorias text[] not null,
 nomes text[] not null default '{}',
 memoria text[] not null default '{}',
 criancas text[] not null default '{}'
);
insert into ceia.evento(id,fim,categorias) values(1,'2026-12-24 20:00:00-03',
 array['Desastre Natural','Modo Avião','Detetive da Família','Capa de Revista - Melhor Pijama','Prato de Ouro','Rei / Rainha dos Cacarecos','Tô Chegando','Wi-Fi da Ceia','Papagaio de Ouro','Melhor Risada']) on conflict (id) do nothing;
create table if not exists ceia.acesso(chave bytea primary key,admin boolean not null default false, votos jsonb not null default '{}');
alter table ceia.acesso add column if not exists id uuid default gen_random_uuid() unique;
alter table ceia.acesso add column if not exists nome text;
alter table ceia.acesso add column if not exists convite uuid unique;
alter table ceia.acesso add column if not exists legado boolean not null default true;
alter table ceia.acesso add column if not exists ativo boolean not null default true;
alter table ceia.evento alter column parcial set default false;
update ceia.evento set parcial=false where parcial;
create unique index if not exists nome_eleitor on ceia.acesso(lower(nome)) where not admin;
create table if not exists ceia.figurinhas(
 categoria text not null, lado text not null check(lado in ('E','D')),
 imagem text not null, primary key(categoria,lado)
);
create table if not exists ceia.trajes(
 nome text primary key,
 traje text not null check(traje in ('capa','smoking','vestido'))
);
create table if not exists ceia.fotos(nome text primary key, foto text not null);
alter table ceia.evento add column if not exists ano int not null default 2026;
alter table ceia.evento add column if not exists descricoes jsonb not null default '{}';
-- Corrige a edição ativa. Os arquivos históricos continuam como foram apresentados.
do $$
begin
 if exists(select from ceia.evento where 'Brayan'=any(nomes)) then
  if exists(select from ceia.evento where 'Bryan'=any(nomes)) then
   raise exception 'Existem Brayan e Bryan. Confira os cadastros antes de aplicar a correção.';
  end if;
  update ceia.evento set nomes=array_replace(nomes,'Brayan','Bryan'),
    memoria=array_replace(memoria,'Brayan','Bryan'),criancas=array_replace(criancas,'Brayan','Bryan');
  update ceia.acesso set nome='Bryan' where not admin and nome='Brayan';
  update ceia.fotos set nome='Bryan' where nome='Brayan';
  update ceia.acesso a set votos=(select jsonb_object_agg(k,case when v='Brayan' then 'Bryan' else v end)
   from jsonb_each_text(a.votos) x(k,v))
   where not admin and exists(select from jsonb_each_text(a.votos) x where x.value='Brayan');
 end if;
end $$;
create table if not exists ceia.historico(
 id bigint generated always as identity primary key, ano int not null,
 criado timestamptz not null default clock_timestamp(), dados jsonb not null
);
create or replace function public.copa(token text, escolha jsonb default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare e ceia.evento; a ceia.acesso; aberto boolean; mostrar boolean; placar jsonb; resultado jsonb;
begin
 select * into a from ceia.acesso where ativo and ((legado and chave=sha256(convert_to(token,'UTF8'))) or (not admin and convite::text=token)) for update;
 if not found then raise exception 'Token inválido'; end if;
 select * into strict e from ceia.evento where id=1 for share;
 if escolha is not null then
  if a.admin or jsonb_typeof(escolha)<>'object' or (select count(*) from jsonb_object_keys(escolha))<>cardinality(e.categorias)
   or exists(select from jsonb_each_text(escolha) x where not (x.key=any(e.categorias)) or x.value is null or not(x.value=any(e.nomes)))
  then raise exception 'Cédula inválida'; end if;
  if clock_timestamp()>=e.fim then raise exception 'Encerrada'; end if;
  update ceia.acesso set votos=escolha where chave=a.chave returning * into a;
 end if;
 aberto:=clock_timestamp()<e.fim;
 mostrar:=a.admin and (not aberto or e.antecipado);
 if mostrar then
  with contagem as (
    select x.key categoria,x.value nome,count(*) total from ceia.acesso b cross join lateral jsonb_each_text(b.votos) x
    where not b.admin and x.key=any(e.categorias) group by 1,2
  ), classificados as (
    select *,rank() over(partition by categoria order by total desc) as pos from contagem
  ), linhas as (
    select * from contagem union all
    select 'Campeão da Ceia',nome,count(*) from classificados where pos=1 group by nome
  ) select jsonb_agg(l order by total desc,nome) into placar from linhas l;
 end if;
 resultado:=to_jsonb(e)||case when a.admin then jsonb_build_object(
  'eleitores',coalesce((select jsonb_agg(jsonb_build_object('id',id,'nome',coalesce(nome,''),'ativo',ativo,'codigo',convite,'votou',votos<>'{}'::jsonb) order by nome) from ceia.acesso where not admin),'[]'::jsonb),
  'trajes',coalesce((select jsonb_object_agg(nome,traje) from ceia.trajes),'{}'::jsonb),
  'figurinhas',coalesce((select jsonb_object_agg(lado||categoria,imagem) from ceia.figurinhas),'{}'::jsonb),
  'fotos',coalesce((select jsonb_object_agg(nome,foto) from ceia.fotos),'{}'::jsonb)
 ) else '{}'::jsonb end ||jsonb_build_object('versao',7,'admin',a.admin,'aberto',aberto,'votos',a.votos,
 'show',a.admin and (not aberto or e.antecipado),'mostrar',mostrar,'placar',coalesce(placar,'[]'::jsonb));
 if a.admin then
  if not aberto and (select dados from ceia.historico where ano=e.ano order by id desc limit 1)
    is distinct from (resultado-'eleitores') then
   insert into ceia.historico(ano,dados) values(e.ano,resultado-'eleitores');
  end if;
  resultado:=resultado||jsonb_build_object('historico',coalesce((
   select jsonb_agg(jsonb_build_object('id',id,'ano',ano,'criado',criado) order by id desc) from ceia.historico
  ),'[]'::jsonb));
 end if;
 return resultado;
end $$;
revoke all on function public.copa(text,jsonb) from public,authenticated;
grant execute on function public.copa(text,jsonb) to anon;

create or replace function public.definir_fim(token text, prazo timestamptz)
returns jsonb language plpgsql security definer set search_path='' as $$
begin
 perform 1 from ceia.acesso where chave=sha256(convert_to(token,'UTF8')) and admin for update;
 if not found then raise exception 'Acesso restrito'; end if;
 if prazo is null or not isfinite(prazo) then raise exception 'Prazo inválido'; end if;
 if exists(select from ceia.evento where fim<=clock_timestamp()) then
  perform public.copa(token,null);
 end if;
 update ceia.evento set fim=prazo where id=1;
 return public.copa(token,null);
end $$;
revoke all on function public.definir_fim(text,timestamptz) from public,authenticated;
grant execute on function public.definir_fim(text,timestamptz) to anon;
notify pgrst, 'reload schema';


create or replace function public.gerir_ceia(token text, acao text, alvo uuid, pessoa text, imagem text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare n text:=btrim(pessoa);
begin
 perform 1 from ceia.acesso where chave=sha256(convert_to(token,'UTF8')) and admin for update;
 if not found then raise exception 'Acesso restrito'; end if;
 if n is null or length(n) not between 1 and 80 then raise exception 'Nome inválido'; end if;
 case acao
 when 'desativar','reativar' then
  update ceia.acesso set ativo=(acao='reativar'),legado=false,
   convite=case when acao='reativar' then gen_random_uuid() else null end
   where id=alvo and not admin and ativo=(acao='desativar');
  if not found then raise exception 'Acesso já atualizado ou inexistente'; end if;
 when 'memoria','criancas' then
  if exists(select from ceia.evento where fim<=clock_timestamp()) then
   perform public.copa(token,null);
  end if;
  select coalesce((select x from ceia.evento e cross join lateral unnest(e.nomes) t(x)
    where lower(x)=lower(n) limit 1),n) into n;
  update ceia.evento set
   memoria=case when acao='memoria' then array_append(memoria,n) else memoria end,
   criancas=case when acao='criancas' then array_append(criancas,n) else criancas end
   where id=1 and not exists(select from unnest(case when acao='memoria' then memoria else criancas end) t(x)
     where lower(x)=lower(n));
  if not found then raise exception 'Nome já cadastrado'; end if;
 when 'criar' then
  insert into ceia.acesso(chave,nome,convite,legado)
   values(sha256(convert_to(gen_random_uuid()::text,'UTF8')),n,gen_random_uuid(),false);
 when 'vincular' then
  update ceia.acesso set nome=n where id=alvo and not admin;
  if not found then raise exception 'Eleitor inexistente'; end if;
 when 'renovar' then
  update ceia.acesso set convite=gen_random_uuid(),legado=false where id=alvo and not admin and ativo;
  if not found then raise exception 'Eleitor inexistente'; end if;
 when 'trajes' then
  if imagem is null or jsonb_typeof(imagem::jsonb)<>'object' or exists(
   select from jsonb_each_text(imagem::jsonb) x
   where x.value is null or x.value not in ('capa','smoking','vestido')
    or not exists(select from ceia.evento where x.key=any(nomes))
  ) then raise exception 'Traje ou candidato inválido'; end if;
  if exists(select from ceia.evento where fim<=clock_timestamp()) then
   perform public.copa(token,null);
  end if;
  insert into ceia.trajes(nome,traje)
   select key,value from jsonb_each_text(imagem::jsonb)
   on conflict(nome) do update set traje=excluded.traje;
 when 'descricao' then
  if n<>'Campeão da Ceia' and not exists(select from ceia.evento where n=any(categorias)) then
   raise exception 'Categoria inválida';
  end if;
  if imagem is not null and length(btrim(imagem)) not between 1 and 280 then raise exception 'Descrição inválida'; end if;
  if exists(select from ceia.evento where fim<=clock_timestamp()) then
   perform public.copa(token,null);
  end if;
  update ceia.evento set descricoes=case when imagem is null then descricoes-n
    else jsonb_set(descricoes,array[n],to_jsonb(btrim(imagem))) end where id=1;
 when 'figurinhaE','figurinhaD' then
  if n not in ('Campeão da Ceia','Sempre em nossos corações','Estrelinhas da ceia') and not exists(select from ceia.evento where n=any(categorias)) then
   raise exception 'Categoria inválida';
  end if;
  if exists(select from ceia.evento where fim<=clock_timestamp()) then
   perform public.copa(token,null);
  end if;
  if imagem is null then
   delete from ceia.figurinhas where categoria=n and lado=right(acao,1);
  elsif length(imagem)<=165000 and imagem ~ '^data:image/(webp|gif|png|jpeg);base64,[A-Za-z0-9+/=]+$' then
   insert into ceia.figurinhas values(n,right(acao,1),imagem)
    on conflict(categoria,lado) do update set imagem=excluded.imagem;
  else raise exception 'Figurinha inválida'; end if;
 when 'foto' then
  if exists(select from ceia.evento where fim<=clock_timestamp()) then
   perform public.copa(token,null);
  end if;
  if not exists(select from ceia.evento where n=any(nomes||memoria||criancas))
     and not exists(select from ceia.acesso where nome=n and not admin) then raise exception 'Pessoa inválida'; end if;
  if imagem is null then delete from ceia.fotos where nome=n;
  elsif length(imagem)<=160000 and imagem ~ '^data:image/jpeg;base64,[A-Za-z0-9+/=]+$' then
   insert into ceia.fotos values(n,imagem) on conflict(nome) do update set foto=excluded.foto;
  else raise exception 'Foto inválida'; end if;
 else raise exception 'Ação inválida';
 end case;
 return public.copa(token,null);
end $$;
revoke all on function public.gerir_ceia(text,text,uuid,text,text) from public,authenticated;
grant execute on function public.gerir_ceia(text,text,uuid,text,text) to anon;

create or replace function public.versao_ceia() returns int language sql as $$select 7$$;
grant execute on function public.versao_ceia() to anon;

create or replace function public.rever_ceia(token text, edicao bigint)
returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if not exists(select from ceia.acesso where chave=sha256(convert_to(token,'UTF8')) and admin) then
  raise exception 'Acesso restrito';
 end if;
 return (select dados from ceia.historico where id=edicao);
end $$;
revoke all on function public.rever_ceia(text,bigint) from public,authenticated;
grant execute on function public.rever_ceia(text,bigint) to anon;
