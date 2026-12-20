begin;
set local standard_conforming_strings=on;
-- ESTRUTURA
create table if not exists ceia.antes_v3 as
 select id,votos from ceia.acesso where not admin;
-- VINCULOS
update ceia.acesso set convite=gen_random_uuid() where not admin and convite is null;
update ceia.evento set categorias=array_remove(categorias,'Campeão da Ceia');
update ceia.acesso a set votos=coalesce((
 select jsonb_object_agg(k,case when v='Thiago' then 'Thiago Guinho' else v end)
 from jsonb_each_text(a.votos) x(k,v) where k<>'Campeão da Ceia'
),'{}'::jsonb) where not admin and votos<>'{}'::jsonb;
do $$
begin
 if exists(select from ceia.evento where 'Thiago'=any(nomes)) then
  update ceia.evento set nomes=array_replace(nomes,'Thiago','Thiago Guinho');
  update ceia.acesso set nome='Thiago Guinho' where nome='Thiago' and not admin;
  update ceia.evento set nomes=array_append(nomes,'Tiago Penguim') where not ('Tiago Penguim'=any(nomes));
  insert into ceia.acesso(chave,nome,convite,legado)
   values(sha256(convert_to(gen_random_uuid()::text,'UTF8')),'Tiago Penguim',gen_random_uuid(),false)
   on conflict do nothing;
 end if;
end $$;
notify pgrst, 'reload schema';
commit;