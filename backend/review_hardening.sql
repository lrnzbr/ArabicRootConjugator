-- Keep privileged implementations outside exposed schemas. The public API
-- delegates as the caller; private implementations still check UID and roles.
begin;
alter function public.review_identity() set schema review_private;
alter function public.apply_as_expert(text,text) set schema review_private;
alter function public.submit_translation(uuid,jsonb) set schema review_private;
alter function public.review_translation(uuid,integer,text,text) set schema review_private;
alter function public.manage_expert(uuid,text,text) set schema review_private;
create function public.review_identity() returns jsonb language sql stable security invoker set search_path='' as $$ select review_private.review_identity() $$;
create function public.apply_as_expert(p_name text,p_qualifications text) returns void language sql security invoker set search_path='' as $$ select review_private.apply_as_expert(p_name,p_qualifications) $$;
create function public.submit_translation(p_id uuid,p_payload jsonb) returns uuid language sql security invoker set search_path='' as $$ select review_private.submit_translation(p_id,p_payload) $$;
create function public.review_translation(p_id uuid,p_version integer,p_decision text,p_note text) returns void language sql security invoker set search_path='' as $$ select review_private.review_translation(p_id,p_version,p_decision,p_note) $$;
create function public.manage_expert(p_user_id uuid,p_decision text,p_note text) returns void language sql security invoker set search_path='' as $$ select review_private.manage_expert(p_user_id,p_decision,p_note) $$;
revoke all on function public.review_identity(),public.apply_as_expert(text,text),public.submit_translation(uuid,jsonb),public.review_translation(uuid,integer,text,text),public.manage_expert(uuid,text,text) from public,anon;
grant execute on function public.review_identity(),public.apply_as_expert(text,text),public.submit_translation(uuid,jsonb),public.review_translation(uuid,integer,text,text),public.manage_expert(uuid,text,text) to authenticated;
revoke all on function review_private.review_identity(),review_private.apply_as_expert(text,text),review_private.submit_translation(uuid,jsonb),review_private.review_translation(uuid,integer,text,text),review_private.manage_expert(uuid,text,text) from public,anon;
grant execute on function review_private.review_identity(),review_private.apply_as_expert(text,text),review_private.submit_translation(uuid,jsonb),review_private.review_translation(uuid,integer,text,text),review_private.manage_expert(uuid,text,text) to authenticated;
alter policy application_read on public.expert_applications using(user_id=(select auth.uid()) or (select review_private.has_role(array['admin'])));
alter policy submission_read on public.translation_submissions using(submitter_id=(select auth.uid()) or (select review_private.has_role(array['expert','admin'])));
alter policy audit_read on public.review_audit using((select review_private.has_role(array['admin'])));
notify pgrst,'reload schema';
commit;
