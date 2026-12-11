#!/usr/bin/env bash
# Pousse la version FORMATEUR (énoncés + corrigés + outils) vers le dépôt privé formateur.
# Deuxième historique Git (.git-formateur) sur le même dossier : le dépôt public (origin, .git) n'est pas touché.
# Usage, depuis la racine du dépôt : bash scripts/pousser-formateur.sh "message du commit"
#   bash scripts/pousser-formateur.sh --essai  : liste ce qui partirait, sans rien envoyer
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
DEPOT=https://github.com/Rym28/-Formateur-Mettre-en-oeuvre-une-usine-logicielle-Open-Source.git
g() { git --git-dir=.git-formateur --work-tree=. "$@"; }

if [ ! -d .git-formateur ]; then
  git init -q --bare .git-formateur
  g config core.bare false
  g config core.autocrlf "$(git config core.autocrlf || echo false)"
  g symbolic-ref HEAD refs/heads/main
  g remote add origin "$DEPOT"
fi
grep -qx '/.git-formateur/' .git/info/exclude 2>/dev/null || echo '/.git-formateur/' >> .git/info/exclude

# Jamais versionnés, même dans le dépôt formateur
SECRETS=(
  ':(exclude,glob).git-formateur/**'
  ':(exclude,glob)**/.terraform/**'
  ':(exclude,glob)**/*.tfstate'  ':(exclude,glob)**/*.tfstate.*'
  ':(exclude,glob)**/*.pem'      ':(exclude,glob)**/*.key'
  ':(exclude,glob)**/*.p12'      ':(exclude,glob)**/*.pfx'
  ':(exclude,glob)**/*.csv'      ':(exclude,glob)**/.env'
  ':(exclude,glob)**/*kubeconfig*'
  ':(exclude,glob)**/.jeton*'    ':(exclude,glob)**/*.age'
  ':(exclude,glob)**/__pycache__/**'
  ':(exclude,glob)**/target/**'  ':(exclude,glob)**/node_modules/**'
  ':(exclude,glob)**/*.jar'      ':(exclude,glob)**/~$*'
)
# Contenu public (règles du .gitignore) + contenu réservé au formateur (forcé)
g add -A -- . "${SECRETS[@]}"
FORMATEUR=()
for p in corrections scripts .agents AGENTS.md pgm Demo supports .githooks *.pptx labs/0[4567]-bis-*; do [ -e "$p" ] && FORMATEUR+=("$p"); done
g add -f -A -- "${FORMATEUR[@]}" "${SECRETS[@]}" ':(exclude)config' ':(exclude,glob)site/**'
g rm -r -q --cached --ignore-unmatch -- config labsuser.pem >/dev/null

# Contrôle : aucun secret dans ce qui va partir (la fausse clé AWS de l'atelier 07 est autorisée)
MOTIFS='glpat-[A-Za-z0-9_-]{20}|gl(dt|rt|ft)-[A-Za-z0-9_-]{20}|sq[apu]_[0-9a-f]{40}|gh[pousr]_[A-Za-z0-9]{36}|AKIA[0-9A-Z]{16}|ASIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----|aws_secret_access_key *= *[A-Za-z0-9/+]{40}|client-key-data: *[A-Za-z0-9+/=]{40}'
if g grep -I -n -E --cached "$MOTIFS" | grep -v 'AKIA7QX4MZP2LKD9WTRB'; then
  echo "ARRÊT : secret probable ci-dessus. Retirez-le, puis relancez." >&2; g reset -q; exit 1
fi

if [ "${1:-}" = "--essai" ]; then
  g diff --cached --name-only | cut -d/ -f1 | sort | uniq -c
  g diff --cached --name-only | grep -iE 'tfstate|\.pem$|\.csv$|\.env$|kubeconfig|^config$|\.terraform/|jeton' || echo "(aucun fichier sensible dans la liste)"
  g reset -q; exit 0
fi
if g diff --cached --quiet; then echo "Rien de nouveau à pousser."; exit 0; fi
g commit -q -m "${1:-Mise à jour de la version formateur}"
g push -u origin main
g log --oneline -1
