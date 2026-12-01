-- Ejecutar una sola vez en Supabase > SQL Editor.
-- 1024 es la dimensión del modelo de embeddings bge-m3.

create extension if not exists vector with schema extensions;

create table if not exists public.documents (
  id bigserial primary key,
  content text,
  metadata jsonb,
  embedding extensions.vector(1024)
);

-- Sin políticas: solo la clave secreta (service role) puede leer o escribir.
alter table public.documents enable row level security;

create or replace function public.match_documents (
  query_embedding extensions.vector(1024),
  match_count int default null,
  filter jsonb default '{}'
) returns table (id bigint, content text, metadata jsonb, similarity float)
language plpgsql
set search_path = public, extensions
as $$
#variable_conflict use_column
begin
  return query
  select id, content, metadata,
         1 - (documents.embedding <=> query_embedding) as similarity
  from documents
  where metadata @> filter
  order by documents.embedding <=> query_embedding
  limit match_count;
end;
$$;

-- Permisos explícitos: desde 2026 Supabase no da acceso automático a las tablas nuevas.
-- Solo se autoriza a service_role (la clave secreta de n8n); anon y authenticated quedan sin acceso.
grant select, insert, update, delete on table public.documents to service_role;
grant usage, select on sequence public.documents_id_seq to service_role;
grant execute on function public.match_documents(extensions.vector, int, jsonb) to service_role;
