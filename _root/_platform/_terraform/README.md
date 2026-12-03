# _terraform

AWS infrastructure for one project + lane:

- **The lane's S3 bucket** (`main.tf`): data + this folder's Terraform state.
- **Public domains** (`domains.tf`): an Elastic IP for the project's server, and apex +
  www A records for every product that declares a domain.

## The lane's bucket

- One bucket per project and lane: `veratree-<project>-<environment>`, set by hand as
  `S3_COPY_BUCKET`. `S3_COPY_PREFIX` is an optional leading prefix (empty by default).
- The bucket holds both `_s3_copy` data and this folder's state. State mirrors this
  folder's place in the project tree:
  `s3://<bucket>/[prefix/]_root/_platform/_terraform/terraform.tfstate`
- Buckets are created once by hand (state has to live somewhere first), then adopted by
  the `import` blocks in `main.tf`. `prevent_destroy` stops Terraform deleting them.

## Public domains

Products opt in with data, never `.tf` files. A `product.json` one or two levels below
the project home (e.g. `marketing/databyjane.com/product.json`) may say:

```json
"domain": "databyjane.com"
```

For each declared domain Terraform looks up its Route 53 hosted zone (created when the
domain is registered) and manages `databyjane.com` and `www.databyjane.com` A records
pointing at the Elastic IP. Records that already exist are adopted by `import` blocks.
Zones and all other records (MX, TXT, DKIM, ...) are never touched.

All of this happens only in the lane that sets `SERVER_INSTANCE_NAME` (the Name tag of
the EC2 instance serving the domains, normally prod). Other lanes read the same
`product.json` files but manage nothing, so lanes never fight over DNS.

Registering a domain stays manual (a one-time purchase). After that, adding a site is:
add its folder with `"domain"` in `product.json`, run `tf.sh apply` in its lane, deploy.
`_nginx/certs.sh` issues its certificate during the deploy.

## Running it

```bash
bash _root/_platform/_terraform/tf.sh plan
bash _root/_platform/_terraform/tf.sh apply
```

`tf.sh` reads `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `S3_COPY_BUCKET`,
`S3_COPY_PREFIX`, `AWS_REGION`, `ENVIRONMENT` (default `sandbox`) and
`SERVER_INSTANCE_NAME` from the environment, falling back to `_root/_platform/_compose/.env`.
It uses a local `terraform` if installed, otherwise the `hashicorp/terraform` image.

Sandbox runs it by hand when infrastructure changes. Deployed lanes will run it from
GitHub Actions before deploying.
