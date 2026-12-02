# veratree.docs

Public documentation site for VeraTree OS. Sits alongside the other marketing sites
(`niftyedtools.com`, `veratree.os`, `databyjane.com`).

Status: **draft scaffold**. Only the product folder and `product.json` exist so far.

## Not decided yet

- **Site technology.** It may not be Astro, so there is no `_platform/_<framework>/` folder yet.
  Add one once the stack is chosen, following the other sites' `_platform/` layout.
- **Domain.** None assigned yet.

## Not deployed yet

There is deliberately no `_platform/_compose/` or `_platform/_nginx/` folder: `_root/_platform/up.sh`
autodiscovers those, so adding them would put this site into the production deploy.
