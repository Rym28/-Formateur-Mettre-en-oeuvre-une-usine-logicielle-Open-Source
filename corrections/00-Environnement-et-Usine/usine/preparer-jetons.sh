#!/usr/bin/env bash
# À lancer SUR usine-gitlab, après preparer-gitlab.sh : bash preparer-jetons.sh <hôte Jenkins>
# Crée les jetons de Jenkins et le webhook, et écrit sur la sortie des lignes VARIABLE=valeur
# à placer dans /opt/usine/jenkins.env de usine-ci (secrets : ne pas afficher, ne pas versionner).
set -euo pipefail
JENKINS="${1:?usage : bash preparer-jetons.sh <hôte Jenkins>}"
API="https://$(sudo sed -n 's/^GITLAB_HOST=//p' /opt/usine/.env)/api/v4"
ROOT="PRIVATE-TOKEN: $(sudo cat /opt/usine/.jeton-root)"
appel() { curl -sf -H "$ROOT" -H "Content-Type: application/json" "$@"; }
champ() { python3 -c "import json,sys;print(json.load(sys.stdin)['$1'])"; }
P="$API/projects/padel365%2Fpadel365"
EXPIRE=$(date -d '+60 days' +%F)
DT=$(appel -X POST "$P/deploy_tokens" -d '{"name":"jenkins","username":"jenkins-registre","scopes":["read_repository","read_registry","write_registry"]}' | champ token)
GT=$(appel -X POST "$API/projects/padel365%2Fgitops/access_tokens" -d "{\"name\":\"jenkins\",\"scopes\":[\"read_repository\",\"write_repository\"],\"access_level\":30,\"expires_at\":\"$EXPIRE\"}" | champ token)
CROCHET="https://$JENKINS/multibranch-webhook-trigger/invoke?token=padel365"
if ! appel "$P/hooks" | grep -q multibranch-webhook-trigger; then
  appel -X POST "$P/hooks" -d "{\"url\":\"$CROCHET\",\"push_events\":true}" >/dev/null
fi
cat <<FIN
REGISTRY_USER=jenkins-registre
REGISTRY_PASSWORD=$DT
GITOPS_USER=jenkins
GITOPS_TOKEN=$GT
FIN
