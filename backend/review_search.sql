-- Public, RLS-respecting paginated search across every approved meaning.
begin;
create function public.search_published_translations(p_query text default '',p_offset integer default 0,p_limit integer default 50)
returns setof public.published_translations language sql stable security invoker set search_path='' as $$
 select p.* from public.published_translations p
 where position(lower(left(coalesce(btrim(p_query),''),200)) in lower(p.root||' '||p.lemma||' '||p.translation))>0
 order by p.published_at desc,p.submission_id
 limit least(greatest(coalesce(p_limit,50),1),100)
 offset greatest(coalesce(p_offset,0),0)
$$;
revoke all on function public.search_published_translations(text,integer,integer) from public;
grant execute on function public.search_published_translations(text,integer,integer) to anon,authenticated;
commit;
