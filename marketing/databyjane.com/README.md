# databyjane.com

One-page landing page for Jane Meik — part-time data help for school districts.
Astro 4, plain scoped CSS, no JS framework. Layout mirrors `marketing/niftyedtools.com`.

Status: **draft skeleton**. All copy marked `PLACEHOLDER` / `TODO(placeholder)` needs real content,
and `public/images/jane-placeholder.svg` needs a real photo.

## Run locally

```bash
cd marketing/databyjane.com/_platform/_astro
npm install
npm run dev      # http://localhost:4323
npm run build    # static output in dist/
```

## Layout

- `_platform/_astro/src/pages/index.astro` — the page; composes the five sections
- `_platform/_astro/src/components/` — `Layout`, `Hero`, `PartTime`, `Problems`, `Experience`, `Contact`
- `_platform/_astro/src/data/problems.ts` — the problem list; Problems and Experience both read it so each experience item maps to one problem
- `_platform/_astro/src/styles/_tokens.css` — color/layout tokens
- `product.json` — product manifest; component ids match the `<product id>` markers in the source

## Visitor analytics

Give each lead a link like `databyjane.com/?30` (`/?=30` works too). An inline script in
`Layout.astro` posts every page view with `navigator.sendBeacon` to
`POST /api/databyjane.com/visits`, and FastAPI writes one row to `jane.analytics`. Visits with no lead id
are not logged.

- `_data/_postgres/init.sql` — `jane` schema and `jane.analytics` table (`-- @seed: jane.analytics append`)
- `_app/visits/routes.py` — the insert endpoint; also writes each row as parquet under
  `_data/_postgres/nifty/jane/analytics/date=YYYY-MM-DD/` and calls `copy_to_s3` (a no-op unless
  `S3_COPY_ENABLED`), so a rebuilt database reloads every visit
- nginx: the databyjane.com block in `marketing/niftyedtools.com/_platform/_nginx/nginx.prod.conf`
  routes `/api/` to the API container
- `npm run dev` proxies `/api` to a local API on port 8000

```sql
SELECT lead_id, count(*) AS views, min(created_at) AS first_seen, max(created_at) AS last_seen
FROM jane.analytics WHERE lead_id IS NOT NULL GROUP BY lead_id ORDER BY last_seen DESC;
```
