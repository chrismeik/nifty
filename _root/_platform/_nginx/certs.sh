#!/usr/bin/env bash
# Issue a Let's Encrypt certificate (apex + www) for every product domain that doesn't
# have one yet. Existing certificates are left to the certbot service's renew loop.
#
#   ENVIRONMENT=prod CERTBOT_EMAIL=you@example.com bash _root/_platform/_nginx/certs.sh
#
# Needs:
#   - a compose service named "certbot" with the certbot_www/certbot_certs volumes
#   - nginx answering /.well-known/acme-challenge/ from /var/www/certbot on port 80
#     for any host (a default_server block), so a brand-new domain can be verified
#     before it has a server block of its own
#   - the domain's DNS already pointing at this server (_terraform/domains.tf)
#
# Run it BEFORE testing/restarting nginx: a server block that references a missing
# certificate fails `nginx -t`, so issuing first lets a new site ship its HTTPS block
# in the same deploy. Exits 1 if any certificate could not be issued.
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UP=(bash "$DIR/../up.sh")
: "${CERTBOT_EMAIL:?CERTBOT_EMAIL is not set}"

failed=0
for domain in $(bash "$DIR/domains.sh"); do
  if "${UP[@]}" run --rm --no-deps --entrypoint sh certbot -c "test -d /etc/letsencrypt/live/$domain" >/dev/null 2>&1; then
    echo "certs: $domain ok"
    continue
  fi
  echo "certs: issuing $domain + www.$domain"
  if ! "${UP[@]}" run --rm --no-deps --entrypoint certbot certbot certonly \
      --webroot -w /var/www/certbot -d "$domain" -d "www.$domain" \
      --email "$CERTBOT_EMAIL" --agree-tos --no-eff-email --non-interactive; then
    echo "certs: FAILED $domain (is its DNS pointing at this server?)" >&2
    failed=1
  fi
done
exit $failed
