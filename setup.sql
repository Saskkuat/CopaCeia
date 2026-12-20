create schema if not exists ceia;
revoke all on schema ceia from public,anon,authenticated;
create table if not exists ceia.evento(
 id int primary key check(id=1),
 fim timestamptz not null,
 parcial boolean not null default true,
 antecipado boolean not null default true,
 categorias text[] not null,
 nomes text[] not null default '{}',
 memoria text[] not null default '{}',
 criancas text[] not null default '{}'
);
insert into ceia.evento(id,fim,categorias) values(1,'2026-12-24 20:00:00-03',
 array['Desastre Natural','Modo Avião','Detetive da Família','Capa de Revista - Melhor Pijama','Prato de Ouro','Rei / Rainha dos Cacarecos','Tô Chegando','Wi-Fi da Ceia','Papagaio de Ouro','Melhor Risada','Campeão da Ceia']) on conflict (id) do nothing;
create table if not exists ceia.acesso(chave bytea primary key,admin boolean not null default false, votos jsonb not null default '{}');
create or replace function public.copa(token text, escolha jsonb default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare e ceia.evento; a ceia.acesso; aberto boolean; mostrar boolean; placar jsonb;
begin
 select * into a from ceia.acesso where chave=sha256(convert_to(token,'UTF8')) for update;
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
 mostrar:=(a.admin and (not aberto or e.antecipado)) or (aberto and e.parcial);
 if mostrar then
  select jsonb_agg(t) into placar from (
    select x.key categoria,x.value nome,count(*) total from ceia.acesso b cross join lateral jsonb_each_text(b.votos) x
    where not b.admin group by 1,2 order by 3 desc,2
  ) t;
 end if;
 return to_jsonb(e)||jsonb_build_object('versao',2,'admin',a.admin,'aberto',aberto,'votos',a.votos,
 'show',a.admin and (not aberto or e.antecipado),'mostrar',mostrar,'placar',coalesce(placar,'[]'::jsonb));
end $$;
revoke all on function public.copa(text,jsonb) from public,authenticated;
grant execute on function public.copa(text,jsonb) to anon;

create or replace function public.definir_fim(token text, prazo timestamptz)
returns jsonb language plpgsql security definer set search_path='' as $$
begin
 perform 1 from ceia.acesso where chave=sha256(convert_to(token,'UTF8')) and admin for update;
 if not found then raise exception 'Acesso restrito'; end if;
 if prazo is null or not isfinite(prazo) then raise exception 'Prazo inválido'; end if;
 update ceia.evento set fim=prazo where id=1;
 return public.copa(token,null);
end $$;
revoke all on function public.definir_fim(text,timestamptz) from public,authenticated;
grant execute on function public.definir_fim(text,timestamptz) to anon;
notify pgrst, 'reload schema';
