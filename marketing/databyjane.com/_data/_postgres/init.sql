-- @db: nifty
-- @seed: jane.analytics append

-- =============================================================================
-- SCHEMA: jane
-- Visitor analytics for databyjane.com. One row per page view. lead_id comes
-- from the link Jane sends (databyjane.com/?30).
-- Bootstrap splits this file on semicolons, so keep them out of comments.
-- =============================================================================

-- <product id="4662355e-bc6e-4999-a3cc-c48594eab4b0">
CREATE SCHEMA IF NOT EXISTS jane;

-- <product id="3f7497f0-8a0f-4e70-89df-c537cf095e87">
CREATE TABLE IF NOT EXISTS jane.analytics (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    lead_id     VARCHAR(16),
    event       VARCHAR(30) NOT NULL DEFAULT 'view'
                    CHECK (event IN ('view', 'contact_click')),
    path        VARCHAR(255) NOT NULL DEFAULT '/',
    referrer    VARCHAR(512),
    user_agent  VARCHAR(512),
    ip_address  INET,
    visitor_id  UUID,
    created_at  TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS analytics_lead_id_created
    ON jane.analytics (lead_id, created_at)
-- </product>

-- </product>
