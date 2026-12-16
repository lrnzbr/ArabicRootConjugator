-- Maintainer-only lexical catalog. The app continues to consume validated,
-- versioned offline JSON. Unreviewed PDF material is not a public Data API.
begin;
create schema lexicon_admin;
revoke all on schema lexicon_admin from public, anon, authenticated, service_role;

create table lexicon_admin.sources (
    id text primary key,
    payload jsonb not null check (jsonb_typeof(payload) = 'object' and payload->>'id' = id),
    created_at timestamptz not null default now()
);
create table lexicon_admin.datasets (
    version text primary key,
    schema_version integer not null check (schema_version = 2),
    document jsonb not null check (jsonb_typeof(document) = 'object' and document->>'datasetVersion' = version),
    content_sha256 text not null check (content_sha256 ~ '^[a-f0-9]{64}$'),
    created_at timestamptz not null default now()
);
create table lexicon_admin.records (
    dataset_version text not null references lexicon_admin.datasets(version),
    id text not null,
    kind text not null check (kind in ('root','lexeme','sense','inflection','example','proposal')),
    parent_id text,
    root_key text not null check (char_length(root_key) = 3),
    revision integer not null check (revision > 0),
    review_status text not null check (review_status in ('needsReview','approved','rejected')),
    payload jsonb not null check (jsonb_typeof(payload)='object' and payload->>'id'=id),
    content_sha256 text not null check (content_sha256 ~ '^[a-f0-9]{64}$'),
    search_vector tsvector generated always as (
        to_tsvector('simple', coalesce(payload->>'lemma','') || ' ' || coalesce(payload->>'gloss','') || ' ' ||
            coalesce(payload->>'title','') || ' ' || coalesce(payload->>'arabic','') || ' ' || coalesce(payload->>'translation',''))
    ) stored,
    primary key(dataset_version,id),
    unique(dataset_version,id,kind),
    unique(dataset_version,id,content_sha256),
    foreign key(dataset_version,parent_id) references lexicon_admin.records(dataset_version,id)
        deferrable initially deferred
);
create index lexical_parent_idx on lexicon_admin.records(dataset_version,parent_id);
create index lexical_root_idx on lexicon_admin.records(dataset_version,root_key,kind);
create index lexical_search_idx on lexicon_admin.records using gin(search_vector);
create index lexical_payload_idx on lexicon_admin.records using gin(payload jsonb_path_ops);

create table lexicon_admin.taxonomy_terms (
    dataset_version text not null references lexicon_admin.datasets(version),
    id text not null,
    dimension text not null check (dimension ~ '^[a-z][a-z0-9._-]{0,63}$'),
    label text not null check (length(btrim(label)) > 0),
    payload jsonb not null check (jsonb_typeof(payload)='object' and payload->>'id'=id),
    primary key(dataset_version,id),
    check (id ~ '^[a-z][a-z0-9._-]*:[a-z0-9._-]+$' and split_part(id,':',1)=dimension)
);
create table lexicon_admin.metadata_assertions (
    dataset_version text not null,
    id text not null,
    target_kind text not null check (target_kind in ('root','lexeme','sense','example')),
    target_id text not null,
    term_id text not null,
    origin text not null check (origin in ('imported','editorial','modelProposed')),
    review_status text not null check (review_status in ('needsReview','approved','rejected')),
    confidence double precision check (confidence >= 0 and confidence <= 1),
    details jsonb not null default '{}'::jsonb check (jsonb_typeof(details)='object'),
    payload jsonb not null check (jsonb_typeof(payload)='object' and payload->>'id'=id),
    primary key(dataset_version,id),
    foreign key(dataset_version,target_id,target_kind) references lexicon_admin.records(dataset_version,id,kind),
    foreign key(dataset_version,term_id) references lexicon_admin.taxonomy_terms(dataset_version,id),
    check (case when term_id like 'frequency:%' then coalesce(
        jsonb_typeof(details->'corpusID')='string' and length(btrim(details->>'corpusID'))>0
        and jsonb_typeof(details->'count')='number' and jsonb_typeof(details->'totalTokens')='number'
        and (details->>'count')::numeric >= 0 and (details->>'totalTokens')::numeric > 0
        and (details->>'count')::numeric <= (details->>'totalTokens')::numeric, false)
        else true end)
);
create index lexical_term_filter_idx on lexicon_admin.metadata_assertions(dataset_version,term_id,target_kind,target_id);
create index lexical_metadata_target_idx on lexicon_admin.metadata_assertions(dataset_version,target_id,target_kind);
create index lexical_metadata_details_idx on lexicon_admin.metadata_assertions using gin(details jsonb_path_ops);

-- The full canonical Swift validator runs locally before sync. This transaction
-- additionally enforces snapshot identity, parent links and polymorphic tag FKs.
create function lexicon_admin.import_document(p_document jsonb) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare
    version_name text := p_document->>'datasetVersion';
    document_hash text := pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(p_document::text,'UTF8')),'hex');
    existing_hash text;
    item jsonb;
    config record;
    parent_name text;
    root_name text;
    item_kind text;
    source_ref jsonb;
begin
    if p_document->>'schemaVersion' is distinct from '2' or coalesce(length(btrim(version_name)),0)=0 then
        raise exception 'Expected canonical schema version 2 and a dataset version';
    end if;
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('awzaan-dataset:'||version_name,0));
    select content_sha256 into existing_hash from lexicon_admin.datasets where version=version_name;
    if found then
        if existing_hash is distinct from document_hash then raise exception 'Dataset version already contains different content'; end if;
        return jsonb_build_object('version',version_name,'alreadyImported',true);
    end if;
    for config in select * from (values ('sources'),('roots'),('lexemes'),('senses'),('inflectedForms'),('examples'),('proposals'),('formAvailability')) as fields(name) loop
        if jsonb_typeof(p_document->config.name) is distinct from 'array' then raise exception 'Missing record array: %',config.name; end if;
    end loop;
    for item in select value from jsonb_array_elements(p_document->'sources') loop
        insert into lexicon_admin.sources(id,payload) values(item->>'id',item) on conflict(id) do nothing;
        if not exists(select 1 from lexicon_admin.sources where id=item->>'id' and payload=item) then
            raise exception 'Source identity reused with different provenance; use a new source snapshot';
        end if;
    end loop;
    insert into lexicon_admin.datasets values(version_name,2,p_document,document_hash,now());
    for config in select * from (values
        ('roots','root',null::text), ('lexemes','lexeme','rootID'), ('senses','sense','lexemeID'),
        ('inflectedForms','inflection','lexemeID'), ('examples','example','senseID'), ('proposals','proposal','senseID')
    ) as fields(collection,kind,parent_field) loop
        for item in select value from jsonb_array_elements(p_document->config.collection) loop
            parent_name := case when config.parent_field is null then null else item->>config.parent_field end;
            if config.kind='root' then
                select string_agg(value,'') into root_name from jsonb_array_elements_text(item->'consonants');
            else
                select root_key into root_name from lexicon_admin.records where dataset_version=version_name and id=parent_name;
                if not found then raise exception 'Missing or out-of-order lexical parent'; end if;
            end if;
            if jsonb_typeof(item->'citations') is distinct from 'array' then raise exception 'Missing citations'; end if;
            for source_ref in select value from jsonb_array_elements(item->'citations') loop
                if not exists(select 1 from jsonb_array_elements(p_document->'sources') s where s->>'id'=source_ref->>'sourceID') then
                    raise exception 'Citation points outside dataset sources';
                end if;
            end loop;
            insert into lexicon_admin.records(dataset_version,id,kind,parent_id,root_key,revision,review_status,payload,content_sha256)
            values(version_name,item->>'id',config.kind,parent_name,root_name,
                case when config.kind in ('sense','proposal') then (item->>'revision')::integer else 1 end,
                item#>>'{review,status}',item,pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(item::text,'UTF8')),'hex'));
        end loop;
    end loop;
    if p_document ? 'metadata' and p_document->'metadata'<>'null'::jsonb then
        if p_document#>>'{metadata,schemaVersion}' is distinct from '1' then raise exception 'Unsupported metadata version'; end if;
        for item in select value from jsonb_array_elements(p_document#>'{metadata,terms}') loop
            insert into lexicon_admin.taxonomy_terms values(version_name,item->>'id',item->>'dimension',item->>'label',item);
        end loop;
        for item in select value from jsonb_array_elements(p_document#>'{metadata,assertions}') loop
            if jsonb_typeof(item->'citations') is distinct from 'array' or jsonb_array_length(item->'citations')=0 then
                raise exception 'Metadata claim needs evidence';
            end if;
            for source_ref in select value from jsonb_array_elements(item->'citations') loop
                if source_ref->>'coverage' is distinct from 'metadata' or not exists(
                    select 1 from jsonb_array_elements(p_document->'sources') s where s->>'id'=source_ref->>'sourceID') then
                    raise exception 'Metadata claim has invalid source evidence';
                end if;
            end loop;
            insert into lexicon_admin.metadata_assertions values(version_name,item->>'id',item->>'targetKind',item->>'targetID',item->>'termID',
                item->>'origin',item#>>'{review,status}',(item->>'confidence')::double precision,coalesce(item->'details','{}'::jsonb),item);
        end loop;
    end if;
    return jsonb_build_object('version',version_name,'alreadyImported',false,
        'records',(select count(*) from lexicon_admin.records where dataset_version=version_name),
        'metadataAssertions',(select count(*) from lexicon_admin.metadata_assertions where dataset_version=version_name));
end;
$$;
revoke all on function lexicon_admin.import_document(jsonb) from public,anon,authenticated,service_role;
alter table lexicon_admin.sources enable row level security;
alter table lexicon_admin.datasets enable row level security;
alter table lexicon_admin.records enable row level security;
alter table lexicon_admin.taxonomy_terms enable row level security;
alter table lexicon_admin.metadata_assertions enable row level security;
revoke all on all tables in schema lexicon_admin from public,anon,authenticated,service_role;
comment on schema lexicon_admin is 'Private lexical ingestion and metadata catalog. No mobile or anonymous access. Review and source reuse are separate decisions.';
commit;
