-- =============================================================================
-- SCHEMA: platform
-- Job tracking shared across all products (see _app/_jobs).
-- =============================================================================

CREATE SCHEMA IF NOT EXISTS platform;

CREATE TABLE IF NOT EXISTS platform.jobs (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product     VARCHAR(100) NOT NULL,
    job_type    VARCHAR(100) NOT NULL,
    target_date DATE,
    scope       VARCHAR(255),
    status      VARCHAR(50) NOT NULL DEFAULT 'pending'
                    CHECK (status IN ('pending', 'running', 'done', 'failed')),
    started_at  TIMESTAMP WITH TIME ZONE,
    finished_at TIMESTAMP WITH TIME ZONE,
    error       TEXT,
    metadata    JSONB NOT NULL DEFAULT '{}',
    created_at  TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE platform.jobs ADD COLUMN IF NOT EXISTS scope VARCHAR(255);

-- One completed job per product/job_type/date/scope — prevents duplicate runs.
-- scope is nullable so NULLIF is used to treat NULL as a distinct value per row.
CREATE UNIQUE INDEX IF NOT EXISTS jobs_done_unique
    ON platform.jobs (product, job_type, target_date, COALESCE(scope, ''))
    WHERE status = 'done';
