-- Runs after the candidate schema in an isolated test database.
begin;
set local role authenticated;
set local request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select public.submit_feedback('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    '{"datasetVersion":"test-1","root":"كتب","lexemeID":"lexeme:كتب:1","senseID":"sense:كتب:1:1","senseRevision":1,"target":"inflection","cellID":"imperfect:jussive:active:third:singular:masculine","displayedText":"يَكْتُبْ"}',
    'arabicForm', 'Test correction', '', '2026-10-19T18:00:00Z');
-- A retry returns the same receipt without another row.
select public.submit_feedback('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    '{"datasetVersion":"test-1","root":"كتب","lexemeID":"lexeme:كتب:1","senseID":"sense:كتب:1:1","senseRevision":1,"target":"inflection","cellID":"imperfect:jussive:active:third:singular:masculine","displayedText":"يَكْتُبْ"}',
    'arabicForm', 'Test correction', '', '2026-10-19T18:00:00Z');
do $$
declare r public.feedback_reports%rowtype; invalid jsonb;
begin
    if (select count(*) from public.feedback_reports) <> 1 then raise exception 'Retry duplicated a report'; end if;
    select * into r from public.feedback_reports limit 1;
    if r.reporter_id <> auth.uid() or r.review_status <> 'pending' or r.created_at is null then raise exception 'Server identity/defaults incorrect'; end if;
    begin
        perform public.submit_feedback(r.id, r.context, r.category, 'Changed payload', '', r.client_created_at);
        raise exception 'Changed retry unexpectedly accepted';
    exception when sqlstate '22000' then null; end;
    foreach invalid in array array[r.context - 'cellID', jsonb_set(r.context, '{target}', 'null'), jsonb_set(r.context, '{senseRevision}', '0'), jsonb_set(r.context, '{root}', '"xx"')] loop
        begin
            perform public.submit_feedback(gen_random_uuid(), invalid, r.category, r.comment, '', r.client_created_at);
            raise exception 'Invalid JSON context unexpectedly accepted';
        exception when check_violation then null; end;
    end loop;
    begin
        insert into public.feedback_reports(id, context, category, comment, client_created_at, review_status)
        values (gen_random_uuid(), r.context, r.category, r.comment, now(), 'reviewed');
        raise exception 'Client approved its own report';
    exception when insufficient_privilege then null; end;
    begin
        insert into public.feedback_reports(id, context, category, comment, client_created_at, reporter_id)
        values (gen_random_uuid(), r.context, r.category, r.comment, now(), '22222222-2222-2222-2222-222222222222');
        raise exception 'Client spoofed reporter identity';
    exception when insufficient_privilege then null; end;
    begin
        update public.feedback_reports set comment = 'Changed';
        raise exception 'Client updated a report';
    exception when insufficient_privilege then null; end;
    begin
        delete from public.feedback_reports;
        raise exception 'Client deleted a report';
    exception when insufficient_privilege then null; end;
    begin
        perform public.submit_feedback(gen_random_uuid(), r.context, r.category, ' ', '', r.client_created_at);
        raise exception 'Blank comment accepted';
    exception when check_violation then null; end;
    for i in 1..19 loop
        perform public.submit_feedback(('00000000-0000-0000-0000-' || lpad(i::text,12,'0'))::uuid,
            r.context, r.category, 'Quota fixture', '', r.client_created_at);
    end loop;
    if (select count(*) from public.feedback_reports) <> 20 then raise exception 'Quota fixture incorrect'; end if;
    begin
        perform public.submit_feedback(gen_random_uuid(), r.context, r.category, 'Over quota', '', r.client_created_at);
        raise exception 'Quota was not enforced';
    exception when sqlstate 'P0001' then
        if sqlerrm <> 'Daily report limit reached' then raise; end if;
    end;
    -- Existing receipt remains retryable even at the quota boundary.
    if public.submit_feedback(r.id, r.context, r.category, r.comment, r.suggested_text, r.client_created_at) <> r.id then
        raise exception 'Quota blocked idempotent retry';
    end if;
end;
$$;

set local request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
do $$ begin
    if exists (select 1 from public.feedback_reports) then raise exception 'Other user can read reports'; end if;
    begin
        perform public.submit_feedback('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
            '{"datasetVersion":"test","root":"كتب","lexemeID":"l","senseID":"s","senseRevision":1,"target":"sense","displayedText":"text"}',
            'meaning', 'Other user collision', '', now());
        raise exception 'Other user can claim an existing receipt';
    exception when insufficient_privilege then null; end;
end; $$;

reset role;
set local role anon;
set local request.jwt.claim.sub = '';
do $$ begin
    begin
        perform count(*) from public.feedback_reports;
        raise exception 'Unauthenticated reads allowed';
    exception when insufficient_privilege then null; end;
    begin
        perform public.submit_feedback(gen_random_uuid(), '{}', 'meaning', 'Anonymous', '', now());
        raise exception 'Unauthenticated writes allowed';
    exception when insufficient_privilege then null; end;
end; $$;
reset role;
commit;
select 'PASS: feedback RLS, ownership, protected fields, validation, idempotency and serialized quota checks' as result;
