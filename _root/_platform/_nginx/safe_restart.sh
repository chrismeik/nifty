#!/usr/bin/env bash
# Apply nginx config changes and renewed certificates without risking an outage.
#
#   ENVIRONMENT=prod bash _root/_platform/_nginx/safe_restart.sh
#
# Why a restart: nginx's config is a single-file bind mount, and `git pull` replaces
# that file instead of editing it, so a running container keeps reading the old copy
# and `nginx -s reload` changes nothing. A restart re-reads the file (~1-2 s blip).
#
# 1. Test the new config with `nginx -t` in a throwaway container that has the same
#    image, network and mounts as the running one. If it fails, stop here: the
#    running nginx is untouched.
# 2. Restart nginx.
# 3. Check nginx is running and every product domain completes an HTTPS request.
#    If not, put the previous config back, restart again, and exit 1.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UP=(bash "$DIR/../up.sh")
CONF_DEST=/etc/nginx/conf.d/default.conf
HTTPS_PORT="${NGINX_HTTPS_PORT:-443}"

NGINX="$("${UP[@]}" ps -q nginx)"
[[ -n "$NGINX" ]] || { echo "nginx: no running nginx container" >&2; exit 1; }

IMAGE="$(docker inspect "$NGINX" --format '{{.Config.Image}}')"
NETWORK="$(docker inspect "$NGINX" --format '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}' | awk '{print $1}')"

mounts=() conf_src=""
while IFS='|' read -r src dst; do
  [[ -z "$src" ]] && continue
  mounts+=(-v "$src:$dst:ro")
  [[ "$dst" == "$CONF_DEST" ]] && conf_src="$src"
done < <(docker inspect "$NGINX" --format '{{range .Mounts}}{{if eq .Type "volume"}}{{.Name}}{{else}}{{.Source}}{{end}}|{{.Destination}}{{println}}{{end}}')
[[ -n "$conf_src" ]] || { echo "nginx: can't find the mounted $CONF_DEST" >&2; exit 1; }

echo "nginx: testing $conf_src"
if ! docker run --rm --network "$NETWORK" "${mounts[@]}" "$IMAGE" nginx -t; then
  echo "nginx: config test FAILED, running nginx left unchanged" >&2
  exit 1
fi

previous="$(mktemp)"
docker exec "$NGINX" cat "$CONF_DEST" > "$previous"

healthy() {
  sleep 3
  [[ "$(docker inspect "$NGINX" --format '{{.State.Running}}')" == "true" ]] || return 1
  local domain code
  for domain in $(bash "$DIR/domains.sh"); do
    # Only a failed connection/TLS handshake (000) counts: a 5xx from a site that is
    # down is that site's problem, and rolling nginx back would not fix it.
    code="$(curl -sk -o /dev/null -m 10 -w '%{http_code}' --resolve "$domain:$HTTPS_PORT:127.0.0.1" "https://$domain:$HTTPS_PORT/" || true)"
    echo "nginx: https://$domain -> $code"
    [[ "$code" != "000" ]] || return 1
  done
}

echo "nginx: restarting"
docker restart "$NGINX" >/dev/null
if healthy; then
  echo "nginx: restarted OK"
  rm -f "$previous"
  exit 0
fi

echo "nginx: unhealthy after restart, rolling back to the previous config" >&2
docker logs --tail 20 "$NGINX" >&2 || true
# Write the old config into the mounted file, restart onto it, then restore the repo's
# copy. git replaces the file, so the restarted container keeps the old config while
# the working tree stays clean for the next `git pull`.
cat "$previous" > "$conf_src"
docker restart "$NGINX" >/dev/null
git -C "$(dirname "$conf_src")" checkout -- "$conf_src" 2>/dev/null || true
rm -f "$previous"
sleep 3
echo "nginx: rolled back (running=$(docker inspect "$NGINX" --format '{{.State.Running}}'))" >&2
exit 1
