-- Candidate schema for the dedicated Awzaan Supabase project.
-- No canonical dictionary text is changed by accepting a report.
begin;

create schema if not exists juthoor_private;
revoke all on schema juthoor_private from public, anon;
grant usage on schema juthoor_private to authenticated;

create table public.feedback_reports (
    id uuid primary key,
    reporter_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
    schema_version smallint not null default 1 check (schema_version = 1),
    context jsonb not null,
    category text not null check (category in ('arabicForm', 'meaning', 'example', 'missingData', 'other')),
    comment text not null check (length(btrim(comment)) > 0 and octet_length(comment) <= 8000),
    suggested_text text not null default '' check (octet_length(suggested_text) <= 2000),
    client_created_at timestamptz not null,
    created_at timestamptz not null default now(),
    review_status text not null default 'pending' check (review_status in ('pending', 'reviewed', 'dismissed')),
    review_note text,
    reviewed_at timestamptz,
    constraint feedback_context_valid check (coalesce((
        jsonb_typeof(context) = 'object'
        and octet_length(context::text) <= 8192
        and context ?& array['datasetVersion', 'root', 'lexemeID', 'senseID', 'senseRevision', 'target', 'displayedText']
        and jsonb_typeof(context->'datasetVersion') = 'string' and length(context->>'datasetVersion') between 1 and 120
        and jsonb_typeof(context->'root') = 'string' and length(context->>'root') = 3
        and jsonb_typeof(context->'lexemeID') = 'string' and length(context->>'lexemeID') between 1 and 400
        and jsonb_typeof(context->'senseID') = 'string' and length(context->>'senseID') between 1 and 400
        and jsonb_typeof(context->'senseRevision') = 'number' and (context->>'senseRevision') ~ '^[1-9][0-9]{0,8}$'
        and context->>'target' in ('sense', 'inflection', 'example')
        and jsonb_typeof(context->'displayedText') = 'string'
        and (context->>'target' <> 'inflection' or (jsonb_typeof(context->'cellID') = 'string' and length(context->>'cellID') between 1 and 400))
    ), false))
);
create index feedback_reporter_created_idx on public.feedback_reports(reporter_id, created_at desc);
create index feedback_pending_idx on public.feedback_reports(created_at) where review_status = 'pending';

alter table public.feedback_reports enable row level security;
revoke all on public.feedback_reports from public, anon, authenticated;
grant select on public.feedback_reports to authenticated;
grant insert (id, context, category, comment, suggested_text, client_created_at) on public.feedback_reports to authenticated;

create policy feedback_read_own on public.feedback_reports for select to authenticated
using ((select auth.uid()) = reporter_id);
create policy feedback_insert_own on public.feedback_reports for insert to authenticated
with check ((select auth.uid()) = reporter_id and review_status = 'pending');
-- There are deliberately no client UPDATE or DELETE grants/policies.

create function juthoor_private.feedback_budget() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
    if auth.uid() is null or new.reporter_id is distinct from auth.uid() then
        raise exception 'Unauthenticated report' using errcode = '42501';
    end if;
    -- Serialize per-user quota checks, including concurrent device retries.
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(auth.uid()::text, 0));
    if exists (select 1 from public.feedback_reports where id = new.id and reporter_id = auth.uid()) then
        return new;
    end if;
    if (select count(*) from public.feedback_reports where reporter_id = auth.uid() and created_at > now() - interval '24 hours') >= 20 then
        raise exception 'Daily report limit reached' using errcode = 'P0001';
    end if;
    return new;
end;
$$;
revoke all on function juthoor_private.feedback_budget() from public, anon;
grant execute on function juthoor_private.feedback_budget() to authenticated;
create trigger enforce_feedback_budget before insert on public.feedback_reports
for each row execute function juthoor_private.feedback_budget();

create function public.submit_feedback(
    p_id uuid, p_context jsonb, p_category text, p_comment text,
    p_suggestion text, p_client_created_at timestamptz
) returns uuid language plpgsql security invoker set search_path = '' as $$
declare existing public.feedback_reports%rowtype;
begin
    if auth.uid() is null then raise exception 'Authentication required' using errcode = '42501'; end if;
    insert into public.feedback_reports(id, context, category, comment, suggested_text, client_created_at)
    values (p_id, p_context, p_category, p_comment, p_suggestion, p_client_created_at)
    on conflict (id) do nothing;
    select * into existing from public.feedback_reports where id = p_id and reporter_id = auth.uid();
    if not found then raise exception 'Report could not be accepted' using errcode = '42501'; end if;
    if existing.context is distinct from p_context or existing.category is distinct from p_category
        or existing.comment is distinct from p_comment or existing.suggested_text is distinct from p_suggestion
        or existing.client_created_at is distinct from p_client_created_at then
        raise exception 'Report ID already used with different content' using errcode = '22000';
    end if;
    return existing.id;
end;
$$;
revoke all on function public.submit_feedback(uuid, jsonb, text, text, text, timestamptz) from public, anon;
grant execute on function public.submit_feedback(uuid, jsonb, text, text, text, timestamptz) to authenticated;

comment on table public.feedback_reports is 'Untrusted learner reports. review_status never approves or replaces canonical dictionary content.';
commit;
