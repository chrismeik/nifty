# Public domains: one Elastic IP for the project's server, plus apex + www A records
# for every product that declares a domain.
#
# Products opt in with data only, never .tf files. A product.json one or two levels
# below the project home (e.g. marketing/databyjane.com/product.json) may carry:
#
#   "domain": "databyjane.com"
#
# Everything here is created only when SERVER_INSTANCE_NAME is set, which only the
# lane that owns the public server does (prod). Other lanes see the same product.json
# files but create nothing, so two lanes never fight over the same DNS records.
#
# Only the records listed here are managed. Zones (created by domain registration)
# and every other record in them (MX, TXT, DKIM, ...) are left alone.

locals {
  manage_domains = var.server_instance_name != ""

  product_files = setunion(
    fileset(var.project_home, "*/*/product.json"),
    fileset(var.project_home, "*/*/*/product.json"),
  )

  domains = local.manage_domains ? toset(compact([
    for f in local.product_files :
    try(jsondecode(file("${var.project_home}/${f}")).domain, "")
  ])) : toset([])

  # One entry per record: "databyjane.com" and "www.databyjane.com" for each domain.
  records = merge([
    for d in local.domains : {
      (d)          = { domain = d, name = d }
      ("www.${d}") = { domain = d, name = "www.${d}" }
    }
  ]...)
}

data "aws_instance" "server" {
  count = local.manage_domains ? 1 : 0

  filter {
    name   = "tag:Name"
    values = [var.server_instance_name]
  }

  filter {
    name   = "instance-state-name"
    values = ["running", "stopped"]
  }
}

# A fixed public IP, so stopping/starting the server never changes what DNS points at.
resource "aws_eip" "server" {
  count  = local.manage_domains ? 1 : 0
  domain = "vpc"

  tags = {
    Name = "${var.server_instance_name}-eip"
  }
}

resource "aws_eip_association" "server" {
  count         = local.manage_domains ? 1 : 0
  instance_id   = data.aws_instance.server[0].id
  allocation_id = aws_eip.server[0].id
}

data "aws_route53_zone" "domain" {
  for_each     = local.domains
  name         = each.value
  private_zone = false
}

# Records that already exist (created by hand before this file) are adopted rather
# than recreated. Import blocks are no-ops once a record is in state.
import {
  for_each = local.records
  to       = aws_route53_record.a[each.key]
  id       = "${data.aws_route53_zone.domain[each.value.domain].zone_id}_${each.value.name}_A"
}

resource "aws_route53_record" "a" {
  for_each = local.records

  zone_id = data.aws_route53_zone.domain[each.value.domain].zone_id
  name    = each.value.name
  type    = "A"
  ttl     = 300
  records = [aws_eip.server[0].public_ip]
}
