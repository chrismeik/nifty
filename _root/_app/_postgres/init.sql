-- =============================================================================
-- SCHEMA: system
-- =============================================================================

CREATE SCHEMA IF NOT EXISTS system;

CREATE TABLE IF NOT EXISTS system.products (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name        VARCHAR(255) NOT NULL UNIQUE,
    type        VARCHAR(50),
    description TEXT,
    status      VARCHAR(50) NOT NULL DEFAULT 'active',
    created_at  TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    modified_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);


-- Tracks parent/child relationships between products.
-- source_id → target_id with a typed edge (child, parent).
CREATE TABLE IF NOT EXISTS system.product_relationships (
    source_id   UUID NOT NULL REFERENCES system.products(id) ON DELETE CASCADE,
    target_id   UUID NOT NULL REFERENCES system.products(id) ON DELETE CASCADE,
    kind        VARCHAR(50) NOT NULL CHECK (kind IN ('child', 'parent', 'dependency')),
    PRIMARY KEY (source_id, target_id, kind)
);
