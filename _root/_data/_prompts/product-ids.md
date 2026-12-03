# Products: Registry and Tagging

Everything in a Veratree project is a product: the platform, a department, a website, a page, a schema, a pipeline step, a container. Each product has a permanent UUID, is registered in a `product.json`, and, where its code shares a file with other products, is tagged in that code with the same UUID.

The registry is live. At API startup `_app/_postgres/lifecycle.py` writes every product and edge into `system.products` and `system.product_relationships`, and `_app/_graphiti/lifecycle.py` mirrors the same graph into Neo4j. Grepping a UUID returns the product's whole scope: its manifest, its tagged code, and everything that depends on it.

---

## What counts as a product

A thing is a product when it has its own purpose and a boundary you could point at: you would want to find all of its code, alert on it, or delete it as one unit. If you would describe it to someone by name ("the worker container", "the hero section", "the leads table", "the contacts step"), it is a product.

There are two kinds, and they differ only in where they are declared:

| Kind | Declared in | Ownership of files |
|------|-------------|--------------------|
| **Folder product** | its own `<folder>/product.json` | owns every file under its folder, down to the next folder that has its own `product.json` |
| **Inline product** | an object in its parent's `children` array | owns nothing by location; owns exactly the code wrapped in its tags |

Promote an inline product to a folder product when it gets files of its own or grows many children.

**Not products:** caches (`__pycache__`, `.terraform`), generated output, data partitions (`date=YYYY-MM-DD/`), and secrets (`.env`). Folders that are gitignored on purpose (for example the host-only `_root/_ops/utils/`) stay unregistered until they are tracked.

---

## The product tree (fractal groups)

The same shape repeats at every level, so a product is described by where it sits:

```
project home                 (veratree/root, veratree/marketing, veratree/product, veratree/finance, veratree/ops, veratree/bot)
├── _root                    system: the platform, synced from root into every project
│   ├── _app                 runtime modules: _fastapi, _dramatiq, _apscheduler, _postgres, _jobs, ...
│   ├── _data                platform data: _postgres (system SQL), _prompts, _docs
│   ├── _platform            infrastructure: _compose (and its containers), _nginx, _terraform
│   └── _ops                 operations: _dataops/_s3_copy
└── <department or product>  marketing, product, finance, ops, bot, ...
    ├── <product>            niftyedtools.com, attendance, feeds, ...
    │   ├── <sub-product>    powerschool, notify, ...
    │   │   └── inline       webpage → component → sub-component
    │   │                    database → schema → table
    │   │                    pipeline → task
    │   └── _app, _data, _platform   templated slots, each its own folder product
    └── ...
```

- **Project home.** The top folder has no `product.json`. Top-level manifests list the shared project-home id `93997f5a-b389-462e-b910-892d76aba8ec` as their parent, and bootstrap skips that edge because the node is not on disk.
- **`_root` system tree.** Every module (`_app/_postgres`, `_platform/_nginx`, ...) is a folder product of type `system`, named by its path, and keeps all of its pieces in its own folder (see `structure.md`, Module fragments). A container belongs to the module whose `compose.yml` defines it.
- **Department and product trees.** Business products live beside `_root`. They use the same `_app` / `_data` / `_platform` slots and nest sub-products as plain (non-underscore) folders.
- **Inline leaves.** Pages, components, schemas, tables, and pipeline steps are usually inline children of the folder product that holds their files.

---

## product.json schema

```json
{
  "id": "uuid-v4",
  "name": "_root/_platform/_compose",
  "type": "system",
  "description": "One sentence.",
  "status": "active",
  "parents": ["parent-uuid"],
  "children": [
    "folder-sub-product-uuid",
    {
      "id": "uuid-v4",
      "name": "product/attendance/notify-contacts",
      "type": "system",
      "description": "One sentence.",
      "status": "active",
      "parents": ["uuid-of-_compose"],
      "children": [],
      "dependencies": ["uuid-of-_root/_app/_jobs"]
    }
  ],
  "dependencies": [],
  "capabilities": {},
  "schedules": []
}
```

| Field | Rule |
|-------|------|
| `id` | UUID v4, generated once (`python3 -c "import uuid; print(uuid.uuid4())"`), never changed or reused. |
| `name` | Unique across the project (`system.products.name` is `UNIQUE`). Folder products use their path from the project home (`_root/_app/_jobs`, `product/attendance`). Inline products use the parent name plus a slug (`product/attendance/notify-contacts`), or, for web components, a kebab-case name prefixed by the page (`index-hero-stats`). |
| `type` | One of `system`, `department`, `product`, `webpage`, `component`, `database`, `schema`, `table`, `pipeline`, `task`, `adapter`. Add a new type to this list before using it. |
| `parents` | Direct parents only. Folder products list their folder parent. A product may have more than one parent. |
| `children` | A **string** is the id of a folder sub-product (it has its own `product.json`). An **object** is an inline product with this full schema, recursively. Keep links two-way: the child lists the parent in `parents`, and the parent lists the child in `children`. |
| `dependencies` | Products this one *uses* but does not own (a page using `nav`, a pipeline using `_root/_app/_jobs`). Ownership goes in `parents` and `children`. Products list the `_root` modules they rely on here. |
| `capabilities` | Bootstrap and discovery flags, such as `"routes": true`. `"core": true` marks a `_root` module every project needs. |
| `schedules` | Optional cron or interval jobs. See `structure.md`. |

---

## Tagging in code

### The ownership rule

A file is owned by the nearest `product.json` above it, so **most code needs no tag**. Add a tag only where a block of code belongs to a different product than the file's folder:

1. **Inline products.** Code for an inline child (a page section, a table, a pipeline step) is wrapped in that child's tag, even inside its parent's folder.
2. **Shared and aggregate files.** Files that collect pieces of many products wrap each piece in its owner's tag. In `_root` the assembled files (`_app/requirements.txt`, `_platform/_compose/.env.example`) are tagged by `assemble.py`; nothing tags them by hand.

In `_root`, a tag you would have to write by hand outside a module's folder is a sign the code has leaked: move it into the module as a fragment instead.

Leave untagged: code owned by the file's own folder product, file-wide boilerplate (imports, resets, headers, `-- @seed:` lines), and shared pieces with no single owner (for example the `redis` library, which several modules use).

Every tag is an open and close pair with the same UUID, and the UUID must exist in some `product.json`. Tags nest, and an inner tag closes before its outer tag. Each tag sits on its own line.

### Tag syntax by language

| Language group | Files | Open / close |
|----------------|-------|--------------|
| Markup | `.html`, `.astro` templates, JSX/TSX markup | `<product id="uuid">` … `</product>` (a real element) |
| Stylesheets | `.css`, `.scss`, `<style>` blocks | `/* <product id="uuid"> */` … `/* </product> */` |
| SQL | `.sql` | `-- <product id="uuid">` … `-- </product>` |
| Hash-comment files | `.py`, `.yml`/`.yaml`, `.toml`, `.sh`, `Dockerfile`, `.tf`, `nginx.conf`, `requirements.txt`, `.env.example` | `# <product id="uuid">` … `# </product>` |
| C-style scripts | `.js`, `.ts`, `.mjs`, Astro frontmatter | `// <product id="uuid">` … `// </product>` |
| Markdown | `.md` | `<!-- <product id="uuid"> -->` … `<!-- </product> -->` |
| JSON | `.json` | No tag, since JSON has no comments. `product.json` is itself the registration, and other JSON is owned by its folder. Split a JSON file that mixes products. |

### Language rules

**HTML and Astro markup.** Wrap the DOM a product owns, nesting page, then section, then sub-section. Do not wrap a component's own `<slot />` or layout root with its own id, because the file already belongs to it through `product.json`. Do not tag resets, global tokens, or page-level layout wrappers.

**CSS.** The id matches the HTML tag for the same product. Fold `@media` rules into the block they affect. Do not tag resets, `html`/`body`, `@import`, or shared utilities (`.container`, `.section`). Delete dead CSS rather than tagging it.

**SQL.** Wrap a schema, and nest each table it owns inside it. Keep `-- @db:` and `-- @seed:` lines at the top of the file, outside any tag. Never put a `;` on a tag line, because bootstrap splits `init.sql` on semicolons.

**Python.** Modules are owned by their folder and are not tagged. When a module is an inline product, such as a pipeline step under `_app/tasks/`, wrap the whole file: the open tag on line 1 above the docstring and the close tag on the last line. In an aggregator file, wrap only whole top-level blocks (functions, classes, or import groups), never part of an expression. The `_PRODUCT` string used by `_jobs` is a job label, not a tag, so do not replace it with a UUID.

**YAML.** Put the tag at the indentation of the key it wraps, and wrap the whole entry. A module's own `compose.yml` needs no tags. Do not tag top-level keys (`services:`, `volumes:`).

**requirements.txt, .env.example, and other line-based config.** Wrap the lines one product needs, under the existing section comment. Leave lines that several products share untagged.

**Markdown.** Docs inside a product's own folder are untagged. In shared docs (such as `_prompts/`), tag a section only when the whole section documents one product, and do not tag passing mentions.

---

## Checking the registry

Run these checks after adding or moving products:

- Every tracked folder has a `product.json`, except the project home and gitignored folders.
- Every id is unique, every `children` string resolves to a manifest, and every parent lists the child back.
- A folder product's `name` equals its path from the project home.
- Every UUID in a tag exists in some `product.json` (otherwise it is an orphaned tag), and every inline product has at least one tag (otherwise it is untagged or dead).

```bash
# Orphaned tags: tag UUIDs with no manifest entry
comm -23 \
  <(git grep -hoE '<product id="[0-9a-f-]{36}"' -- ':!*product.json' | grep -oE '[0-9a-f-]{36}' | sort -u) \
  <(git grep -hoE '"id": *"[0-9a-f-]{36}"' -- '*product.json' | grep -oE '[0-9a-f-]{36}' | sort -u)
```

---

## Using the ids

- **Development.** Before changing a feature, grep its UUID. The hits are its manifest, its tagged code, and the manifests that depend on it, which together are the full scope of the change.
- **Cleanup.** An orphaned tag, an inline product with no tags, or an untagged block of unused code each point to dead or misfiled code.
- **Monitoring.** Errors and slow queries map to a product id, and the parent chain rolls them up: an alert on `index-hero-stats` rolls up to `index-hero`, then `index`, then `niftyedtools.com`.
