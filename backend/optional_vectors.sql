-- Optional future semantic-search layer, NOT required for ingestion/tag filters.
-- Apply only when an actual embedding model and evaluation set are selected.
begin;
create extension if not exists vector with schema extensions;
create table lexicon_admin.embedding_models (
    id text primary key,
    dimensions integer not null check(dimensions>0),
    configuration jsonb not null check(jsonb_typeof(configuration)='object'),
    unique(id,dimensions)
);
create table lexicon_admin.embeddings (
    dataset_version text not null,
    record_id text not null,
    content_sha256 text not null,
    model_id text not null,
    dimensions integer not null,
    embedding extensions.vector not null,
    primary key(dataset_version,record_id,model_id),
    foreign key(model_id,dimensions) references lexicon_admin.embedding_models(id,dimensions),
    foreign key(dataset_version,record_id,content_sha256) references lexicon_admin.records(dataset_version,id,content_sha256),
    check(extensions.vector_dims(embedding)=dimensions)
);
create index lexical_embedding_content_idx on lexicon_admin.embeddings(dataset_version,record_id,content_sha256);
create index lexical_embedding_model_idx on lexicon_admin.embeddings(model_id,dimensions);
alter table lexicon_admin.embedding_models enable row level security;
alter table lexicon_admin.embeddings enable row level security;
revoke all on lexicon_admin.embedding_models,lexicon_admin.embeddings from public,anon,authenticated,service_role;
-- Build model/dimension-specific ANN indexes only after measurement. Query a
-- single model and dimension; a similarity score never proves a usage label.
commit;
