create schema if not exists ceia;
revoke all on schema ceia from public,anon,authenticated;
create table if not exists ceia.evento(
 id int primary key check(id=1),
 fim timestamptz not null,
 parcial boolean not null default false,
 antecipado boolean not null default false,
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
alter table ceia.acesso add column if not exists origens jsonb default '{}';
alter table ceia.acesso add column if not exists ativo boolean not null default true;
alter table ceia.evento alter column parcial set default false;
alter table ceia.evento alter column antecipado set default false;
update ceia.evento set parcial=false,antecipado=false where parcial or antecipado;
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
create table if not exists ceia.copias(
 id bigint generated always as identity primary key,criado timestamptz not null default clock_timestamp(),
 ano int not null,motivo text not null,dados jsonb not null
);
alter table ceia.evento add column if not exists frases jsonb default '{}';
alter table ceia.evento add column if not exists album jsonb default '[]';
create unique index if not exists ceia_fechamento on ceia.copias(ano,motivo) where motivo like 'Encerramento %';
create or replace function ceia.fechamento() returns void language plpgsql security definer set search_path='' as $$
declare e ceia.evento; rotulo text;
begin
 perform pg_advisory_xact_lock_shared(261224);
 select * into e from ceia.evento where id=1 and fim<=clock_timestamp() for share;
 if not found then return; end if;
 rotulo:='Encerramento '||to_char(e.fim at time zone 'America/Sao_Paulo','DD/MM/YYYY HH24:MI:SS');
 if exists(select from ceia.copias where ano=e.ano and motivo=rotulo) then return; end if;
 insert into ceia.copias(ano,motivo,dados) values(e.ano,rotulo,
    jsonb_build_object('evento',to_jsonb(e),
   'acesso',(select jsonb_agg(a) from ceia.acesso a where not admin),
   'fotos',(select jsonb_agg(f) from ceia.fotos f),
   'figurinhas',(select jsonb_agg(f) from ceia.figurinhas f),
   'trajes',(select jsonb_agg(t) from ceia.trajes t))) on conflict do nothing;
end $$;
revoke all on function ceia.fechamento() from public,anon,authenticated;
do $$
begin
 if exists(select from pg_extension where extname='pg_cron') then
  perform cron.schedule('copa-ceia-fechamento','* * * * *','select ceia.fechamento()');
 end if;
exception when others then raise notice 'Sem agendamento. Cópia no primeiro acesso.';
end $$;
create or replace function public.copa(token text, escolha jsonb default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare e ceia.evento; a ceia.acesso; aberto boolean; mostrar boolean; placar jsonb; resultado jsonb;
begin
 perform pg_advisory_xact_lock_shared(261224);
 select * into a from ceia.acesso where ativo and ((legado and chave=sha256(convert_to(token,'UTF8'))) or (not admin and convite::text=token)) for update;
 if not found then raise exception 'Token inválido'; end if;
 select * into strict e from ceia.evento where id=1 for share;
 if escolha is not null then
  if a.admin or jsonb_typeof(escolha)<>'object' or (select count(*) from jsonb_object_keys(escolha))<>cardinality(e.categorias)
   or exists(select from jsonb_each_text(escolha) x where not (x.key=any(e.categorias)) or x.value is null or lower(btrim(x.value))=lower(btrim(a.nome)) or not(x.value=any(e.nomes)))
  then raise exception 'Cédula inválida'; end if;
  if clock_timestamp()>=e.fim then raise exception 'Encerrada'; end if;
  update ceia.acesso set origens='{}',votos=escolha where chave=a.chave returning * into a;
 end if;
 aberto:=clock_timestamp()<e.fim;
 if not aberto then perform ceia.fechamento(); end if;
 mostrar:=a.admin and not aberto;
 if mostrar then
  with contagem as (
    select x.key categoria,x.value nome,count(*) total from ceia.acesso b cross join lateral jsonb_each_text(b.votos) x
    where not b.admin and lower(btrim(x.value)) is distinct from lower(btrim(b.nome)) and x.key=any(e.categorias) group by 1,2
  ), classificados as (
    select *,rank() over(partition by categoria order by total desc) as pos from contagem
  ), linhas as (
    select * from contagem union all
    select 'Campeão da Ceia',nome,count(*) from classificados where pos=1 group by nome
  ) select jsonb_agg(l order by total desc,nome) into placar from linhas l;
 end if;
 resultado:=(to_jsonb(e)-'album'-'frases')||case when a.admin then jsonb_build_object(
  'album',coalesce(e.album,'[]'),'frases',coalesce(e.frases,'{}'),
  'eleitores',coalesce((select jsonb_agg(jsonb_build_object('id',id,'nome',coalesce(nome,''),'ativo',ativo,'codigo',convite,'votou',(select count(*) from jsonb_each_text(votos) where lower(btrim(value)) is distinct from lower(btrim(nome)))>0) order by nome) from ceia.acesso where not admin),'[]'::jsonb),
  'trajes',coalesce((select jsonb_object_agg(nome,traje) from ceia.trajes),'{}'::jsonb),
  'figurinhas',coalesce((select jsonb_object_agg(lado||categoria,imagem) from ceia.figurinhas),'{}'::jsonb),
  'fotos',coalesce((select jsonb_object_agg(nome,foto) from ceia.fotos),'{}'::jsonb)
 ) else jsonb_build_object(
  'nomes',array(select x from unnest(e.nomes) t(x) where lower(btrim(x)) is distinct from lower(btrim(a.nome))),
  'fotos',coalesce((select jsonb_object_agg(nome,foto) from ceia.fotos where aberto and nome=any(e.nomes)
   and lower(btrim(nome)) is distinct from lower(btrim(a.nome))),'{}'::jsonb)
 ) end ||jsonb_build_object('versao',11,'admin',a.admin,'aberto',aberto,
 'votos','{}'::jsonb,'votou',not a.admin and (select count(*) from jsonb_each_text(a.votos)
   where lower(btrim(value)) is distinct from lower(btrim(a.nome)))>0,
 'show',mostrar,'mostrar',mostrar,'placar',coalesce(placar,'[]'::jsonb));
 if a.admin then
  if not aberto and (select dados from ceia.historico where ano=e.ano order by id desc limit 1)
    is distinct from (resultado-'eleitores') then
   insert into ceia.historico(ano,dados) values(e.ano,resultado-'eleitores');
  end if;
  resultado:=resultado||jsonb_build_object(
  'copias',coalesce((select jsonb_agg(jsonb_build_object('id',id,'ano',ano,'criado',criado,'motivo',motivo) order by id desc) from ceia.copias),'[]'::jsonb),
  'lendas',coalesce((select jsonb_agg(jsonb_build_object('ano',h.ano,'nomes',(
   select jsonb_agg(x->>'nome' order by x->>'nome') from jsonb_array_elements(h.dados->'placar') x
   where x->>'categoria'='Campeão da Ceia' and (x->>'total')::int=(
    select max((y->>'total')::int) from jsonb_array_elements(h.dados->'placar') y where y->>'categoria'='Campeão da Ceia'
   )
  )) order by h.ano) from (select distinct on (ano) ano,dados from ceia.historico where ano<e.ano order by ano,id desc) h),'[]'::jsonb),
  'historico',coalesce((
   select jsonb_agg(jsonb_build_object('id',id,'ano',ano,'criado',criado) order by id desc) from ceia.historico where ano<e.ano or (ano=e.ano and not aberto)
  ),'[]'::jsonb));
 end if;
 return resultado;
end $$;
revoke all on function public.copa(text,jsonb) from public,authenticated;
grant execute on function public.copa(text,jsonb) to anon;

-- O link autoriza votar. A chave privada do navegador restringe a leitura
-- às escolhas que ele próprio gravou, sem revelar votos de outros aparelhos.
create or replace function public.cedula_ceia(token text, dispositivo text, categoria text, candidato text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 a ceia.acesso; e ceia.evento; r jsonb; origem text;
begin
 perform pg_advisory_xact_lock_shared(261224);
 if dispositivo is null or dispositivo !~ '^[a-f0-9]{64}$' then raise exception 'Dispositivo inválido'; end if;
 origem:=encode(sha256(convert_to(dispositivo,'UTF8')),'hex');
 if categoria is null then
  r:=public.copa(token,null);
  if (r->>'admin')::boolean or not (r->>'aberto')::boolean then return r; end if;
 end if;
 select * into a from ceia.acesso where ativo and not admin and
  ((legado and chave=sha256(convert_to(token,'UTF8'))) or convite::text=token) for update;
 if not found then raise exception 'Acesso inválido'; end if;
 select * into strict e from ceia.evento where id=1 for share;
 if categoria is null then
  return r || (select jsonb_build_object(
    'registradas',coalesce(jsonb_agg(x.key),'[]'::jsonb),
    'votos',coalesce(jsonb_object_agg(x.key,x.value) filter(where (a.origens->>x.key)=origem),'{}'::jsonb))
   from jsonb_each_text(a.votos) x where x.key=any(e.categorias) and x.value=any(e.nomes)
    and lower(btrim(x.value)) is distinct from lower(btrim(a.nome)));
 end if;
 if not (categoria=any(e.categorias)) or candidato is null or
    (candidato<>'' and (not (candidato=any(e.nomes)) or lower(btrim(candidato))=lower(btrim(a.nome))))
 then raise exception 'Escolha inválida'; end if;
 if clock_timestamp()>=e.fim then raise exception 'Encerrada'; end if;
 if candidato='' then
  update ceia.acesso set votos=votos-categoria,origens=coalesce(origens,'{}')-categoria where id=a.id;
 else
  update ceia.acesso set votos=jsonb_set(votos,array[categoria],to_jsonb(candidato)),
    origens=jsonb_set(coalesce(origens,'{}'),array[categoria],to_jsonb(origem)) where id=a.id;
 end if;
 return jsonb_build_object('ok',true);
end $$;
revoke all on function public.cedula_ceia(text,text,text,text) from public,authenticated;
grant execute on function public.cedula_ceia(text,text,text,text) to anon;

create or replace function public.definir_fim(token text, prazo timestamptz)
returns jsonb language plpgsql security definer set search_path='' as $$
begin
 perform pg_advisory_xact_lock_shared(261224);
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
 perform pg_advisory_xact_lock_shared(261224);
 perform 1 from ceia.acesso where chave=sha256(convert_to(token,'UTF8')) and admin for update;
 if not found then raise exception 'Acesso restrito'; end if;
 perform ceia.fechamento();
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
  update ceia.acesso set nome=n where id=alvo and not admin and votos='{}'::jsonb;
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
 when 'lembranca' then
  if imagem is null or length(imagem)>240000 or imagem !~ '^data:image/jpeg;base64,[A-Za-z0-9+/]+=*$' then raise exception 'Foto inválida'; end if;
  update ceia.evento set album=coalesce(album,'[]')||jsonb_build_array(jsonb_build_object('id',gen_random_uuid(),'foto',imagem,'legenda',n))
   where id=1 and jsonb_array_length(coalesce(album,'[]'))<24;
  if not found then raise exception 'Álbum cheio'; end if;
 when 'excluir_lembranca' then
  update ceia.evento set album=coalesce((select jsonb_agg(x order by ord) from jsonb_array_elements(album) with ordinality a(x,ord) where x->>'id'<>alvo::text),'[]') where id=1 and alvo is not null;
 when 'frase' then
  if n not in ('Campeão da Ceia','Memórias da Ceia') and not exists(select from ceia.evento where n=any(categorias)) then raise exception 'Categoria inválida'; end if;
  if imagem is not null and length(btrim(imagem)) not between 1 and 240 then raise exception 'Frase inválida'; end if;
  update ceia.evento set frases=case when imagem is null then coalesce(frases,'{}')-n else jsonb_set(coalesce(frases,'{}'),array[n],to_jsonb(btrim(imagem))) end where id=1;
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

create or replace function public.versao_ceia() returns int language sql as $$select 11$$;
grant execute on function public.versao_ceia() to anon;

create or replace function public.rever_ceia(token text, edicao bigint)
returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if not exists(select from ceia.acesso where chave=sha256(convert_to(token,'UTF8')) and admin) then
  raise exception 'Acesso restrito';
 end if;
 return (select h.dados-'eleitores'-'votos' from ceia.historico h cross join ceia.evento e
   where h.id=edicao and (h.ano<e.ano or (h.ano=e.ano and clock_timestamp()>=e.fim)));
end $$;
revoke all on function public.rever_ceia(text,bigint) from public,authenticated;
grant execute on function public.rever_ceia(text,bigint) to anon;

-- A consulta periódica não transporta os retratos.
create or replace function public.prazo_ceia(token text)
returns jsonb language sql security definer set search_path='' as $$
 select jsonb_build_object('fim',fim,'aberto',clock_timestamp()<fim) from ceia.evento
 where exists(select from ceia.acesso where ativo and not admin and
  ((legado and chave=sha256(convert_to(token,'UTF8'))) or convite::text=token))
$$;
revoke all on function public.prazo_ceia(text) from public,authenticated;
grant execute on function public.prazo_ceia(text) to anon;

-- A restauração só aceita cópias feitas pelo próprio servidor. O mestre e o histórico não são substituídos.
create or replace function public.edicao_ceia(token text,acao text,ano_atual int,copia bigint,prazo timestamptz)
returns jsonb language plpgsql security definer set search_path='' as $$
declare e ceia.evento; b jsonb; extras jsonb;
begin
 if not exists(select from ceia.acesso where admin and chave=sha256(convert_to(token,'UTF8'))) then
  raise exception 'Acesso restrito';
 end if;
 perform pg_advisory_xact_lock(261224);
 select * into strict e from ceia.evento where id=1 for update;
 if ano_atual is distinct from e.ano then raise exception 'Atualize o painel'; end if;
 if acao='nova' and (clock_timestamp()<e.fim or prazo is null or not isfinite(prazo)
   or extract(year from prazo at time zone 'America/Sao_Paulo')<>e.ano+1) then
  raise exception 'Encerre a edição e informe uma data do ano seguinte';
 end if;
 if acao='restaurar' then
  select dados into strict b from ceia.copias where id=copia;
 end if;
 if e.fim<=clock_timestamp() then perform public.copa(token,null); end if;
 insert into ceia.copias(ano,motivo,dados) values(e.ano,case acao
  when 'nova' then 'Antes da nova edição' when 'restaurar' then 'Antes de restaurar' else 'Manual' end,
  jsonb_build_object('evento',to_jsonb(e),
   'acesso',(select jsonb_agg(a) from ceia.acesso a where not admin),
   'fotos',(select jsonb_agg(f) from ceia.fotos f),
   'figurinhas',(select jsonb_agg(f) from ceia.figurinhas f),
   'trajes',(select jsonb_agg(t) from ceia.trajes t)));
 case acao
 when 'backup' then null;
 when 'restaurar' then
  delete from ceia.acesso where not admin;
  insert into ceia.acesso select * from jsonb_populate_recordset(null::ceia.acesso,nullif(b->'acesso','null'::jsonb)) where not admin;
  delete from ceia.evento where id=1;
  insert into ceia.evento select * from jsonb_populate_record(null::ceia.evento,b->'evento');
  delete from ceia.fotos;
  insert into ceia.fotos select * from jsonb_populate_recordset(null::ceia.fotos,nullif(b->'fotos','null'::jsonb));
  delete from ceia.figurinhas;
  insert into ceia.figurinhas select * from jsonb_populate_recordset(null::ceia.figurinhas,nullif(b->'figurinhas','null'::jsonb));
  delete from ceia.trajes;
  insert into ceia.trajes select * from jsonb_populate_recordset(null::ceia.trajes,nullif(b->'trajes','null'::jsonb));
 when 'nova' then
  extras:=jsonb_build_object('Fiscal da Farofa','Quem mais reclama da comida.',
    'Sumiu na Louça','Quem desaparece na hora de ajudar.',
    'Patrimônio Histórico','Quem sempre conta as mesmas histórias.',
    'CEO do Sofá','Quem dorme primeiro depois da ceia.',
    'Influencer da Família','Quem transforma tudo em conteúdo.',
    'Ministro da Economia','Quem mais tenta economizar até no presente.');
  update ceia.evento set ano=e.ano+1,album='[]',fim=prazo,descricoes=extras||e.descricoes,
   categorias=e.categorias||array(select x from unnest(array['Fiscal da Farofa','Sumiu na Louça',
   'Patrimônio Histórico','CEO do Sofá','Influencer da Família','Ministro da Economia']) t(x)
   where not (x=any(e.categorias))) where id=1;
  update ceia.acesso set origens='{}',votos='{}',legado=false,convite=case when ativo then gen_random_uuid() else null end where not admin;
 else raise exception 'Ação inválida';
 end case;
 return public.copa(token,null);
end $$;
revoke all on function public.edicao_ceia(text,text,int,bigint,timestamptz) from public,authenticated;
grant execute on function public.edicao_ceia(text,text,int,bigint,timestamptz) to anon;
notify pgrst,'reload schema';

-- Uma sessão liga a tela a um único telefone. Apenas o pareamento pede o mestre.
create table if not exists ceia.palcos(
 tela uuid primary key default gen_random_uuid(),
 codigo text unique not null default upper(left(gen_random_uuid()::text,8)),
 celular uuid unique, expira timestamptz not null default clock_timestamp()+interval '4 hours',
 visto timestamptz not null default clock_timestamp(),
 estado jsonb not null default '{}', pedido text, enviado timestamptz
);
create or replace function public.palco_ceia(acao text, chave text, dados jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare p ceia.palcos; cmd text;
begin
 if acao in ('criar','parear') then
  if not exists(select from ceia.acesso where admin and
    ceia.acesso.chave=sha256(convert_to($2,'UTF8'))) then raise exception 'Acesso restrito'; end if;
  delete from ceia.palcos where expira<=clock_timestamp();
  if acao='criar' then
   insert into ceia.palcos default values returning * into p;
   return jsonb_build_object('chave',p.tela,'codigo',p.codigo);
  end if;
  update ceia.palcos set celular=gen_random_uuid(),pedido=null
   where codigo=upper(dados->>'codigo') and visto>clock_timestamp()-interval '30 seconds'
   returning * into p;
  if not found then raise exception 'Tela indisponível'; end if;
  return jsonb_build_object('chave',p.celular,'estado',p.estado);
 end if;
 if acao='fechar' then
  delete from ceia.palcos where tela=$2::uuid;
  return '{}'::jsonb;
 end if;
 if acao='tela' then
  select * into p from ceia.palcos where tela=$2::uuid and expira>clock_timestamp() for update;
  if not found then raise exception 'Sessão encerrada'; end if;
  if p.enviado>clock_timestamp()-interval '6 seconds' and (p.pedido='emergencia' or p.estado->>'passo'=dados->>'passo') then cmd:=p.pedido; end if;
  if p.pedido is not null or p.estado is distinct from dados or p.visto<clock_timestamp()-interval '5 seconds' then
   update ceia.palcos set estado=dados,pedido=null,visto=clock_timestamp() where tela=p.tela;
  end if;
  return jsonb_build_object('pareado',p.celular is not null,'comando',cmd);
 end if;
 select * into p from ceia.palcos where celular=$2::uuid and expira>clock_timestamp() for update;
 if not found then raise exception 'Sessão encerrada'; end if;
 if acao='enviar' then
  cmd:=dados->>'comando';
  if p.visto<clock_timestamp()-interval '12 seconds' or (cmd<>'emergencia' and
    (p.pedido is not null or (p.estado->>'passo') is distinct from (dados->>'passo')))
    or not coalesce((p.estado->'comandos') ? cmd,false) then
   return jsonb_build_object('rejeitado',true,'estado',p.estado);
  end if;
  update ceia.palcos set pedido=cmd,enviado=clock_timestamp() where tela=p.tela;
 end if;
 return jsonb_build_object('estado',p.estado,'online',p.visto>clock_timestamp()-interval '12 seconds',
  'pendente',p.pedido is not null or acao='enviar');
end $$;
revoke all on function public.palco_ceia(text,text,jsonb) from public,authenticated;
grant execute on function public.palco_ceia(text,text,jsonb) to anon;
notify pgrst,'reload schema';
