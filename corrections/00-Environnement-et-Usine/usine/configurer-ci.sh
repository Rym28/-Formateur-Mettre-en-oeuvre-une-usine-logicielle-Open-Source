#!/usr/bin/env bash
# À lancer SUR usine-ci, une fois jenkins.env déposé : sudo bash configurer-ci.sh
# Clé Cosign, jeton et comptes SonarQube, webhook Quality Gate, puis redémarrage de Jenkins.
# Entrées (environnement) : SONAR_ADMIN_PASSWORD, STAGIAIRES="anouar sharanjan christophe testeur"
# Sortie : comptes-sonarqube.csv (à distribuer, puis à supprimer). Relançable.
set -Eeuo pipefail
trap 'echo "Échec ligne $LINENO" >&2' ERR
cd /opt/usine
: "${SONAR_ADMIN_PASSWORD:?}" "${STAGIAIRES:?}"
touch jenkins.env && chmod 600 jenkins.env
if ! grep -q ^COSIGN_PASSWORD= jenkins.env; then
  MDP=$(openssl rand -hex 16)
  B64=$(docker compose exec -T -e COSIGN_PASSWORD="$MDP" jenkins sh -c \
    'cd "$(mktemp -d)" && cosign generate-key-pair >/dev/null 2>&1 && base64 -w0 cosign.key' </dev/null)
  [ -n "$B64" ]
  printf 'COSIGN_PASSWORD=%s\nCOSIGN_KEY_B64=%s\n' "$MDP" "$B64" >> jenkins.env
fi
IP=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$(docker compose ps -q sonarqube)")
sonar() { curl -sf -K <(printf 'user = "admin:%s"\n' "$SONAR_ADMIN_PASSWORD") "http://$IP:9000/api/$1" "${@:2}"; }
if ! grep -q ^SONAR_TOKEN= .env; then
  sonar user_tokens/revoke -d name=jenkins   # reste d'un essai interrompu
  J=$(sonar user_tokens/generate -d name=jenkins -d type=GLOBAL_ANALYSIS_TOKEN | python3 -c 'import json,sys;print(json.load(sys.stdin)["token"])')
  echo "SONAR_TOKEN=$J" >> .env
fi
if ! sonar webhooks/list | grep -q sonarqube-webhook; then
  sonar webhooks/create -d name=jenkins --data-urlencode "url=https://$(sed -n s/^JENKINS_HOST=//p .env)/sonarqube-webhook/" >/dev/null
fi
touch comptes-sonarqube.csv && chmod 600 comptes-sonarqube.csv
for l in $STAGIAIRES; do
  if ! sonar "users/search?q=$l" | python3 -c "import json,sys;sys.exit(0 if any(u['login']=='$l' for u in json.load(sys.stdin)['users']) else 1)"; then
    MDP="Pad-$(openssl rand -hex 6)-Q365"
    sonar users/create -d "login=$l" -d "name=$l" --data-urlencode "password=$MDP" >/dev/null
    echo "$l;$MDP" >> comptes-sonarqube.csv
  fi
done
if ! grep -q '^jeton-analyse;' comptes-sonarqube.csv; then
  J=$(sonar user_tokens/generate -d "name=session-$(date +%s)" -d type=GLOBAL_ANALYSIS_TOKEN | python3 -c 'import json,sys;print(json.load(sys.stdin)["token"])')
  echo "jeton-analyse;$J" >> comptes-sonarqube.csv
fi
docker compose up -d --build jenkins
echo "==> Jenkins et SonarQube configurés."
