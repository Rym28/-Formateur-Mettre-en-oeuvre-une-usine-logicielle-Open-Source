#!/usr/bin/env bash
# À lancer SUR usine-ci, à côté de src.tar (git archive de la branche main de Padel365) :
#   sudo bash publier-images.sh 1.4.0 1.4.1
# Construit et publie api et web dans le registre. Le commit affiché par /api/version est le
# tag de l'image (le chart le transmet à l'API) : le même code suffit pour les deux versions.
set -Eeuo pipefail
R=$(sed -n 's/^REGISTRY_HOST=//p' /opt/usine/.env)
export DOCKER_CONFIG; DOCKER_CONFIG=$(mktemp -d)
trap 'rm -rf "$DOCKER_CONFIG" "$D"' EXIT
D=$(mktemp -d); tar -xf src.tar -C "$D"
sed -n 's/^REGISTRY_PASSWORD=//p' /opt/usine/jenkins.env \
  | docker login "$R" -u "$(sed -n 's/^REGISTRY_USER=//p' /opt/usine/jenkins.env)" --password-stdin >/dev/null
for i in api web; do docker build -q -t "padel365/$i:formateur" "$D/$i"; done
for v in "$@"; do for i in api web; do
  docker tag "padel365/$i:formateur" "$R/padel365/padel365/$i:$v"
  docker push -q "$R/padel365/padel365/$i:$v"
done; done
