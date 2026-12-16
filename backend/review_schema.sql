begin;
create schema review_private;
revoke all on schema review_private from public, anon, authenticated;
create table review_private.members (
 user_id uuid primary key references auth.users(id), role text not null check(role in ('expert','admin','agent')),
 active boolean not null default true, granted_by uuid references auth.users(id), updated_at timestamptz not null default now()
);
alter table review_private.members enable row level security;
create table public.expert_applications (
 user_id uuid primary key references auth.users(id), name text not null, qualifications text not null,
 status text not null default 'pending' check(status in ('pending','approved','rejected','suspended')),
 decision_note text, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.translation_submissions (
 id uuid primary key, submitter_id uuid not null references auth.users(id), payload jsonb not null,
 status text not null default 'pending' check(status in ('pending','approved','rejected','withdrawn')),
 version integer not null default 1, reviewer_id uuid references auth.users(id), review_note text,
 created_at timestamptz not null default now(), reviewed_at timestamptz,
 check(jsonb_typeof(payload)='object' and octet_length(payload::text)<=32000)
);
create index submissions_owner_idx on public.translation_submissions(submitter_id,created_at desc);
create index submissions_queue_idx on public.translation_submissions(status,created_at);
create table public.published_translations (
 submission_id uuid primary key references public.translation_submissions(id), root text not null,
 lemma text not null, translation text not null, language text not null, payload jsonb not null,
 approved_by uuid not null references auth.users(id), published_at timestamptz not null default now()
);
create index published_root_idx on public.published_translations(root);
create table public.review_audit (
 id bigint generated always as identity primary key, actor_id uuid not null references auth.users(id),
 action text not null, target_id uuid not null, details jsonb not null, created_at timestamptz not null default now()
);
alter table public.expert_applications enable row level security;
alter table public.translation_submissions enable row level security;
alter table public.published_translations enable row level security;
alter table public.review_audit enable row level security;

-- Trusted roles come only from owner/admin-managed rows, never editable JWT metadata.
create function review_private.has_role(p_roles text[]) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from review_private.members m join auth.users u on u.id=m.user_id
 where m.user_id=auth.uid() and m.active and m.role=any(p_roles)
 and (m.role='agent' or (u.email_confirmed_at is not null and coalesce(u.is_anonymous,false)=false)))
$$;
revoke all on function review_private.has_role(text[]) from public,anon;
grant usage on schema review_private to authenticated;
grant execute on function review_private.has_role(text[]) to authenticated;
create policy application_read on public.expert_applications for select to authenticated
 using(user_id=auth.uid() or review_private.has_role(array['admin']));
create policy submission_read on public.translation_submissions for select to authenticated
 using(submitter_id=auth.uid() or review_private.has_role(array['expert','admin']));
create policy published_read on public.published_translations for select to anon,authenticated using(true);
create policy audit_read on public.review_audit for select to authenticated using(review_private.has_role(array['admin']));
revoke all on public.expert_applications,public.translation_submissions,public.published_translations,public.review_audit from public,anon,authenticated;
grant select on public.published_translations to anon,authenticated;
grant select on public.expert_applications,public.translation_submissions,public.review_audit to authenticated;

create function public.review_identity() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('userID',auth.uid(),'expert',review_private.has_role(array['expert','admin']),
 'admin',review_private.has_role(array['admin']),'agent',review_private.has_role(array['agent']))
$$;
create function public.apply_as_expert(p_name text,p_qualifications text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or not exists(select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null and coalesce(is_anonymous,false)=false) then
 raise exception 'Sign in with a confirmed email before applying' using errcode='42501'; end if;
 if length(btrim(p_name)) not between 1 and 160 or length(btrim(p_qualifications)) not between 10 and 4000 then raise exception 'Add your name and qualifications'; end if;
 insert into public.expert_applications(user_id,name,qualifications) values(auth.uid(),btrim(p_name),btrim(p_qualifications)) on conflict(user_id) do nothing;
end $$;
create function public.submit_translation(p_id uuid,p_payload jsonb) returns uuid
language plpgsql security definer set search_path='' as $$
declare v_old public.translation_submissions; v_limit integer;
begin
 if auth.uid() is null then raise exception 'Sign in to submit' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(auth.uid()::text,0));
 select * into v_old from public.translation_submissions where id=p_id;
 if found then
 if v_old.submitter_id=auth.uid() and v_old.payload=p_payload then return p_id; end if;
 raise exception 'Submission ID already used'; end if;
 if p_payload is null or jsonb_typeof(p_payload)<>'object' or octet_length(p_payload::text)>32000
 or coalesce(p_payload->>'root','') !~ '^[ءبتثجحخدذرزسشصضطظعغفقكلمنهوي]{3}$'
 or coalesce(length(btrim(p_payload->>'lemma')),0) not between 1 and 200
 or coalesce(length(btrim(p_payload->>'translation')),0) not between 1 and 2000
 or coalesce(p_payload->>'language','') !~ '^[a-z]{2,3}(-[A-Za-z0-9]+)*$'
 or coalesce(length(btrim(p_payload->>'evidence')),0) not between 3 and 8000
 then raise exception 'Root, lemma, language, translation and evidence are required'; end if;
 v_limit:=case when review_private.has_role(array['agent']) then 10000 else 100 end;
 if (select count(*) from public.translation_submissions where submitter_id=auth.uid() and created_at>=date_trunc('day',now()))>=v_limit then raise exception 'Daily submission limit reached'; end if;
 insert into public.translation_submissions(id,submitter_id,payload) values(p_id,auth.uid(),p_payload);
 return p_id;
end $$;
create function public.review_translation(p_id uuid,p_version integer,p_decision text,p_note text) returns void
language plpgsql security definer set search_path='' as $$
declare v_row public.translation_submissions;
begin
 if not review_private.has_role(array['expert','admin']) then raise exception 'Trusted expert required' using errcode='42501'; end if;
 if p_decision not in ('approved','rejected','withdrawn') or coalesce(length(btrim(p_note)),0) not between 3 and 4000 then raise exception 'Decision and review explanation required'; end if;
 select * into v_row from public.translation_submissions where id=p_id for update;
 if not found then raise exception 'Submission not found'; end if;
 if v_row.version<>p_version then raise exception 'Submission changed; reload before reviewing' using errcode='40001'; end if;
 if v_row.submitter_id=auth.uid() then raise exception 'You cannot review your own submission' using errcode='42501'; end if;
 if v_row.status<>'pending' and not review_private.has_role(array['admin']) then raise exception 'Only admins can reverse decisions' using errcode='42501'; end if;
 if p_decision='withdrawn' and not review_private.has_role(array['admin']) then raise exception 'Admin required to unpublish' using errcode='42501'; end if;
 update public.translation_submissions set status=p_decision,version=version+1,reviewer_id=auth.uid(),review_note=btrim(p_note),reviewed_at=now() where id=p_id;
 delete from public.published_translations where submission_id=p_id;
 if p_decision='approved' then
 insert into public.published_translations(submission_id,root,lemma,translation,language,payload,approved_by)
 values(p_id,v_row.payload->>'root',v_row.payload->>'lemma',v_row.payload->>'translation',v_row.payload->>'language',v_row.payload,auth.uid()); end if;
 insert into public.review_audit(actor_id,action,target_id,details) values(auth.uid(),'translation.'||p_decision,p_id,jsonb_build_object('note',p_note,'previousStatus',v_row.status,'version',p_version+1));
end $$;
create function public.manage_expert(p_user_id uuid,p_decision text,p_note text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not review_private.has_role(array['admin']) then raise exception 'Admin required' using errcode='42501'; end if;
 if p_user_id=auth.uid() then raise exception 'Cannot change your own access'; end if;
 if p_decision not in ('approved','rejected','suspended') or coalesce(length(btrim(p_note)),0) not between 3 and 4000 then raise exception 'Decision note required'; end if;
 perform 1 from public.expert_applications where user_id=p_user_id for update;
 if not found then raise exception 'Application not found'; end if;
 if exists(select 1 from review_private.members where user_id=p_user_id and role in ('admin','agent')) then raise exception 'Use owner administration for admin/agent roles'; end if;
 if p_decision='approved' and not exists(select 1 from auth.users where id=p_user_id and email_confirmed_at is not null and coalesce(is_anonymous,false)=false) then raise exception 'Confirmed account required'; end if;
 update public.expert_applications set status=p_decision,decision_note=p_note,updated_at=now() where user_id=p_user_id;
 insert into review_private.members(user_id,role,active,granted_by) values(p_user_id,'expert',p_decision='approved',auth.uid())
 on conflict(user_id) do update set active=excluded.active,granted_by=excluded.granted_by,updated_at=now();
 insert into public.review_audit(actor_id,action,target_id,details) values(auth.uid(),'expert.'||p_decision,p_user_id,jsonb_build_object('note',p_note));
end $$;
revoke all on function public.review_identity(),public.apply_as_expert(text,text),public.submit_translation(uuid,jsonb),public.review_translation(uuid,integer,text,text),public.manage_expert(uuid,text,text) from public,anon;
grant execute on function public.review_identity(),public.apply_as_expert(text,text),public.submit_translation(uuid,jsonb),public.review_translation(uuid,integer,text,text),public.manage_expert(uuid,text,text) to authenticated;
revoke all on all tables in schema review_private from public,anon,authenticated;
commit;
