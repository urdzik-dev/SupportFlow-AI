-- PostgreSQL + pgvector schema for OpenAI text-embedding-3-small (1536 dimensions)
CREATE EXTENSION IF NOT EXISTS vector;

CREATE TABLE IF NOT EXISTS documents (
  id           BIGSERIAL PRIMARY KEY,
  content      TEXT NOT NULL,
  embedding    VECTOR(1536) NOT NULL,
  source_name  TEXT,
  source_url   TEXT,
  chunk_index  INT,
  created_at   TIMESTAMPTZ DEFAULT now()
);

-- Fast cosine similarity search index (HNSW)
CREATE INDEX IF NOT EXISTS documents_embedding_hnsw_idx
  ON documents USING hnsw (embedding vector_cosine_ops);

-- Note: The `support_agent_memory` table for Postgres Chat Memory
-- is auto-created by n8n on first execution.
