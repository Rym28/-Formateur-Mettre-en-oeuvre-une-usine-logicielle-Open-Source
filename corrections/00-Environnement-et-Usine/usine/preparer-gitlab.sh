#!/usr/bin/env bash
# ==============================================================================
# Prépare GitLab pour la session : jeton root, groupe et projet padel365/padel365,
# un compte Developer par stagiaire, protection de main et des branches pratique-*.
# À lancer SUR usine-gitlab (ssh -i labsuser.pem ubuntu@<IP>), une fois GitLab démarré :
#   bash preparer-gitlab.sh stagiaires.txt
# stagiaires.txt : une ligne par stagiaire « identifiant;Prénom Nom;email »
#   anouar;Anouar BOUAYAD;anouar.bouayad@exemple.fr
# Sortie : comptes-gitlab.csv (identifiant;mot de passe initial) à distribuer, puis à supprimer.
# Relançable : ce qui existe déjà est conservé.
# ==============================================================================
set -euo pipefail
LISTE="${1:?usage : bash preparer-gitlab.sh stagiaires.txt}"
GITLAB_HOST="$(sudo sed -n "s/^GITLAB_HOST=//p" /opt/usine/.env)"
API="https://${GITLAB_HOST}/api/v4"
CONTENEUR="$(sudo docker compose -f /opt/usine/compose.yaml ps -q gitlab)"
JETON_FICHIER=/opt/usine/.jeton-root
json() { python3 -c "import sys,json;d=json.load(sys.stdin);print($1)"; }

# 1. Jeton root (portée api), créé une fois et gardé dans /opt/usine/.jeton-root (600)
if [ ! -s "$JETON_FICHIER" ]; then
  JETON="glpat-$(openssl rand -hex 16)"
  sudo docker exec "$CONTENEUR" gitlab-rails runner "
    t = User.find_by_username('root').personal_access_tokens.create!(name: 'preparation-formation',
          scopes: [:api], expires_at: 30.days.from_now)
    t.set_token('${JETON}'); t.save!" >/dev/null
  echo "$JETON" | sudo tee "$JETON_FICHIER" >/dev/null && sudo chmod 600 "$JETON_FICHIER"
fi
ROOT="PRIVATE-TOKEN: $(sudo cat "$JETON_FICHIER")"
appel() { curl -sf -H "$ROOT" -H "Content-Type: application/json; charset=utf-8" "$@"; }

# 2. Inscriptions fermées : seuls les comptes créés ici existent
appel -X PUT "$API/application/settings" -d '{"signup_enabled": false}' >/dev/null

# 3. Groupe et projet
GID=$(appel "$API/groups?search=padel365" | json "next((g['id'] for g in d if g['path']=='padel365'), '')")
[ -n "$GID" ] || GID=$(appel -X POST "$API/groups" -d '{"name":"padel365","path":"padel365","visibility":"internal"}' | json "d['id']")
PID=$(appel "$API/projects/padel365%2Fpadel365" 2>/dev/null | json "d['id']" 2>/dev/null || true)
[ -n "$PID" ] || PID=$(appel -X POST "$API/projects" -d "{\"name\":\"padel365\",\"path\":\"padel365\",\"namespace_id\":$GID,\"visibility\":\"internal\"}" | json "d['id']")
echo "Projet padel365/padel365 : id $PID"
OID=$(appel "$API/projects/padel365%2Fgitops" 2>/dev/null | json "d['id']" 2>/dev/null || true)
[ -n "$OID" ] || OID=$(appel -X POST "$API/projects" -d "{\"name\":\"gitops\",\"path\":\"gitops\",\"namespace_id\":$GID,\"visibility\":\"internal\"}" | json "d['id']")
echo "Projet padel365/gitops : id $OID"

# 4. Comptes stagiaires (Developer sur le projet)
touch comptes-gitlab.csv   # conservé si le script est relancé
chmod 600 comptes-gitlab.csv
while IFS=';' read -r login nom email; do
  [ -z "${login// }" ] && continue
  UID_=$(appel "$API/users?username=$login" | json "d[0]['id'] if d else ''")
  if [ -z "$UID_" ]; then
    MDP="Pad-$(openssl rand -hex 6)-365"
    python3 -c "import json,sys;print(json.dumps({'username':sys.argv[1],'name':sys.argv[2],'email':sys.argv[3],'password':sys.argv[4],'skip_confirmation':True}))" \
      "$login" "$nom" "$email" "$MDP" > /tmp/utilisateur.json
    UID_=$(appel -X POST "$API/users" --data-binary @/tmp/utilisateur.json | json "d['id']")
    rm -f /tmp/utilisateur.json
    echo "$login;$MDP" >> comptes-gitlab.csv
  fi
  for projet in "$PID" "$OID"; do
    appel -X POST "$API/projects/$projet/members" -d "{\"user_id\":$UID_,\"access_level\":30}" >/dev/null 2>&1 || true
  done
  echo "  $login : Developer"
done < "$LISTE"

# 5. Dépôts : poussés une seule fois, si padel365.bundle et gitops.bundle sont présents
pousser() { # $1 : projet   $2 : bundle
  local vide
  vide=$(appel "$API/projects/padel365%2F$1" | json "d['empty_repo']")
  if [ "$vide" != True ]; then echo "Dépôt $1 : déjà rempli, conservé"; return; fi
  if [ ! -f "$2" ]; then echo "Dépôt $1 : $2 absent, rien de poussé"; return; fi
  local d; d=$(mktemp -d)
  git clone -q --mirror "$2" "$d/depot"
  cat > "$d/askpass" <<'FIN'
#!/bin/sh
case "$1" in Username*) echo root ;; *) sudo cat /opt/usine/.jeton-root ;; esac
FIN
  chmod 700 "$d/askpass"
  GIT_ASKPASS="$d/askpass" git -C "$d/depot" push -q "https://${GITLAB_HOST}/padel365/$1.git" '+refs/heads/*:refs/heads/*'
  rm -rf "$d"
  echo "Dépôt $1 : poussé"
}
pousser padel365 padel365.bundle
pousser gitops gitops.bundle

# 6. Protection : personne ne pousse, seuls les Maintainers fusionnent
#    (GitLab ne protège main que partiellement par défaut, et pas les branches pratique-*)
#    Projet gitops : les Developers poussent sur main (chacun dans envs/<prenom>)
proteger() { # $1 : id du projet   $2 : branche   $3 : droit de push
  local enc
  enc=$(python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1],safe=''))" "$2")
  curl -s -o /dev/null -H "$ROOT" -X DELETE "$API/projects/$1/protected_branches/$enc" || true
  appel -X POST "$API/projects/$1/protected_branches" -d "{\"name\":\"$2\",\"push_access_level\":$3,\"merge_access_level\":40}" >/dev/null
  # Vérifie le droit réellement appliqué (vu le 4 décembre 2026 : gitops/main restée en Maintainers)
  local obtenu
  obtenu=$(appel "$API/projects/$1/protected_branches/$enc" | json "d['push_access_levels'][0]['access_level']")
  [ "$obtenu" = "$3" ] || { echo "ERREUR : $2 (projet $1) a le niveau de push $obtenu au lieu de $3" >&2; exit 1; }
  echo "Branche protégée : $2 (projet $1, push : niveau $3, vérifié)"
}
proteger "$PID" main 0
proteger "$PID" 'pratique-*' 0
proteger "$OID" main 30

echo ""
echo "Terminé. Distribuez comptes-gitlab.csv, puis supprimez-le."
