#!/usr/bin/env bash
# Remet à zéro le compte d'un stagiaire sur l'usine partagée, pour qu'un autre stagiaire le réutilise.
# À lancer depuis ce dossier (usine/), sur le poste du formateur (Git Bash) :
#   bash reinitialiser-stagiaire.sh lea              # ESSAI : affiche ce qui serait supprimé, ne touche à rien
#   bash reinitialiser-stagiaire.sh lea --appliquer  # supprime
#   bash reinitialiser-stagiaire.sh lea --appliquer --branches  # et remet main / pratique-* de padel365 à l'état de référence
#   bash reinitialiser-stagiaire.sh --figer          # enregistre l'état de référence de main et pratique-* (usine propre)
#
# Ce qui est nettoyé :
#   GitLab   : MR et commentaires du stagiaire, branches qu'il a créées, ses tags d'image (et signatures Cosign),
#              envs/<prenom> du dépôt gitops, ses jetons d'accès, son activité et ses to-dos ;
#              avec --branches : main / pratique-* du dépôt padel365 remis à l'état de référence (reference-branches.txt).
#              Le dépôt gitops (partagé) n'est jamais remis en arrière : seul envs/<prenom> est retiré.
#   Jenkins  : les jobs de ses branches dans le pipeline multibranche padel365.
#   SonarQube: son projet padel365-<prenom> et ses jetons.
# Ce qui est conservé : le compte, son mot de passe (celui de comptes-gitlab.csv), son rôle dans le groupe.
# Son environnement AWS (bootstrap, cluster, Argo CD, Grafana) est dans son propre compte AWS Academy :
# il le supprime lui-même (Atelier 00, « Le soir, le matin, la fin »).
set -euo pipefail
cd "$(dirname "$0")"

if [ "${1:-}" = "--figer" ]; then MODE=figer; PRENOM=; else
  PRENOM=${1:?Usage : bash reinitialiser-stagiaire.sh <prenom> [--appliquer] | --figer}
  [[ "$PRENOM" =~ ^[a-z0-9_-]+$ ]] || { echo "Identifiant invalide : $PRENOM" >&2; exit 1; }
  MODE=essai; [ "${2:-}" = "--appliquer" ] && MODE=appliquer
  [ "$MODE" = appliquer ] && [ "${3:-}" = "--branches" ] && MODE=appliquer+branches
fi

CLE=${CLE:-labsuser.pem}; [ -f "$CLE" ] || CLE=~/.ssh/usine-vockey.pem
SSH_OPTS=(-i "$CLE" -o UserKnownHostsFile="$HOME/.ssh/known_hosts_usine" -o StrictHostKeyChecking=accept-new -o LogLevel=ERROR)
IP_GITLAB=$(terraform output -json ssh | python -c 'import json,sys;print(json.load(sys.stdin)["gitlab"].split("@")[1])')
IP_CI=$(terraform output -json ssh | python -c 'import json,sys;print(json.load(sys.stdin)["ci"].split("@")[1])')
REF=reference-branches.txt
echo "== Mode : $MODE ${PRENOM:+(compte $PRENOM)}"

# ---------- GitLab (gitlab-rails, sur usine-gitlab) ----------
RUBY=$(cat <<'RB'
mode, name = ENV['REINIT_MODE'], ENV['REINIT_NOM']
ref = Base64.decode64(ENV['REINIT_REF'].to_s).lines.map(&:split).to_h   # "branche sha" par ligne
root = User.find_by_username('root')
pad = Project.find_by_full_path('padel365/padel365'); gitops = Project.find_by_full_path('padel365/gitops')
projets = [pad, gitops].compact
fait = mode.start_with?('appliquer'); branches = mode == 'appliquer+branches'
dit = ->(m) { puts((fait ? '  supprimé : ' : '  à supprimer : ') + m) }

if mode == 'figer'
  pad.repository.branches.each { |b| puts "#{pad.full_path}:#{b.name} #{b.dereferenced_target.id}" if b.name == 'main' || b.name.start_with?('pratique-') }
  exit
end

u = User.find_by_username!(name)
puts "GitLab, compte #{u.username} (#{u.name})"
standard = ->(b) { b == 'main' || b.start_with?('pratique-') }

# Branches créées par le stagiaire (événement de push « création »), ou à son nom, ou dont le dernier commit est de lui
crees = PushEventPayload.joins(:event).where(events: { author_id: u.id }, action: :created, ref_type: :branch).pluck(:ref).uniq
a_supprimer = {}
projets.each do |p|
  p.repository.branches.each do |b|
    next if standard.(b.name)
    c = b.dereferenced_target
    if crees.include?(b.name) || b.name.include?(name) || c.author_email == u.email || c.committer_email == u.email
      (a_supprimer[p] ||= []) << b.name
    end
  end
end
# Commits du stagiaire sur ces branches : sert à reconnaître ses tags d'image (tags = 8 premiers caractères du commit)
commits = a_supprimer.flat_map { |p, bs| bs.flat_map { |b| p.repository.commits(b, limit: 50).map(&:id) } }

# Tags d'image : au nom du stagiaire, ou portant un de ses commits ; plus leurs signatures/attestations Cosign
projets.each do |p|
  p.container_repositories.each do |r|
    tags = r.tags
    siens = tags.select { |t| t.name.split(/[-_.]/).include?(name) || (t.name =~ /\A[0-9a-f]{7,40}\z/ && commits.any? { |c| c.start_with?(t.name) }) }
    digests = siens.map { |t| t.digest.to_s.sub(':', '-') }.uniq
    siens += tags.select { |t| digests.any? { |d| t.name.start_with?(d) } }
    noms = siens.map(&:name).uniq
    next if noms.empty?
    dit.("image #{p.full_path}/#{r.name} : #{noms.join(' ')}")
    Projects::ContainerRepository::DeleteTagsService.new(p, root, tags: noms).execute(r) if fait
  end
end

# MR du stagiaire (avec leurs commentaires), puis ses commentaires sur les MR des autres
MergeRequest.where(author: u, target_project_id: projets.map(&:id)).each do |m|
  dit.("MR !#{m.iid} « #{m.title} » (#{m.state})"); m.destroy! if fait
end
n = Note.where(author: u).count
dit.("#{n} commentaire(s)") if n > 0
Note.where(author: u).find_each(&:destroy) if fait
n = Approval.where(user: u).count
dit.("#{n} approbation(s)") if n > 0
Approval.where(user: u).delete_all if fait

a_supprimer.each do |p, bs|
  bs.each { |b| dit.("branche #{p.full_path}:#{b}"); p.repository.rm_branch(root, b) if fait }
end

# Dossier envs/<prenom> du dépôt gitops (Atelier 06)
if gitops
  fichiers = gitops.repository.ls_files('main').select { |f| f.start_with?("envs/#{name}/") }
  unless fichiers.empty?
    dit.("gitops main:envs/#{name}/ (#{fichiers.size} fichier(s))")
    gitops.repository.commit_files(root, branch_name: 'main', message: "chore: retirer envs/#{name} (compte réinitialisé)",
      actions: fichiers.map { |f| { action: :delete, file_path: f } }) if fait
  end
end

# main et pratique-* de padel365 : retour à l'état de référence (fusion de démonstration, etc.). Touche TOUS les stagiaires.
if ref.empty?
  puts "  (pas de reference-branches.txt : main et pratique-* non vérifiées ; lancez --figer sur une usine propre)"
else
  [pad].each do |p|
    p.repository.branches.each do |b|
      attendu = ref["#{p.full_path}:#{b.name}"]
      next unless attendu && b.dereferenced_target.id != attendu
      puts "  #{branches ? 'remis' : 'a bougé (option --branches pour le remettre)'} : #{p.full_path}:#{b.name} #{b.dereferenced_target.id[0, 8]} -> #{attendu[0, 8]}"
      if branches
        p.repository.write_ref("refs/heads/#{b.name}", attendu)
        p.repository.expire_branches_cache
      end
    end
  end
end

n = PersonalAccessToken.where(user: u).active.count
dit.("#{n} jeton(s) d'accès actif(s)") if n > 0
PersonalAccessToken.where(user: u).active.each(&:revoke!) if fait
n = Event.where(author: u).count + Todo.where(user: u).count
dit.("#{n} événement(s) d'activité et to-do(s)") if n > 0
if fait
  Event.where(author: u).delete_all; Todo.where(user: u).delete_all; Todo.where(author: u).delete_all
end
RB
)
REF_B64=$( [ -f "$REF" ] && base64 -w0 "$REF" || true )
SORTIE=$(printf '%s\n' "$RUBY" | ssh "${SSH_OPTS[@]}" ubuntu@"$IP_GITLAB" \
  "C=\$(sudo docker compose -f /opt/usine/compose.yaml ps -q gitlab); sudo docker exec -i -e REINIT_MODE=$MODE -e REINIT_NOM=$PRENOM -e REINIT_REF=$REF_B64 \$C gitlab-rails runner -")
[ -n "$SORTIE" ] || { echo "GitLab : aucune réponse, arrêt." >&2; exit 1; }
if [ "$MODE" = figer ]; then
  printf '%s\n' "$SORTIE" > "$REF"; echo "État de référence enregistré dans $REF :"; cat "$REF"; exit 0
fi
printf '%s\n' "$SORTIE"

# ---------- Jenkins et SonarQube (sur usine-ci) ----------
SONAR_MDP=$(terraform output -raw mot_de_passe_admin_sonarqube)
CI=$(cat <<'SH'
set -euo pipefail
mode=$1; name=$2; read -r SONAR_MDP
cd /opt/usine
JENKINS_ADMIN_PASSWORD=$(sed -n 's/^JENKINS_ADMIN_PASSWORD=//p' .env)
cj=$(docker compose ps -q jenkins); cs=$(docker compose ps -q sonarqube)
ipj=; [ -n "$cj" ] && ipj=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$cj")
ips=; [ -n "$cs" ] && ips=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$cs")
cookies=$(mktemp); trap 'rm -f $cookies' EXIT
jk() { curl -sfg -b "$cookies" -c "$cookies" -K <(printf 'user = "admin:%s"\n' "$JENKINS_ADMIN_PASSWORD") "$@"; }
sq() { curl -sfg -K <(printf 'user = "admin:%s"\n' "$SONAR_MDP") "http://$ips:9000/api/$1" "${@:2}"; }
echo "Jenkins"
if [ -z "$ipj" ]; then echo "  ARRÊTÉ : rien vérifié. Démarrez l'usine, puis relancez ce script."; else
crumb=$(jk "http://$ipj:8080/crumbIssuer/api/json" | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d["crumbRequestField"]+":"+d["crumb"])')
jk "http://$ipj:8080/job/padel365/api/json?tree=jobs[name]" | python3 -c 'import json,sys;[print(j["name"]) for j in json.load(sys.stdin).get("jobs",[])]' |
while read -r job; do
  dec=$(python3 -c 'import sys,urllib.parse;print(urllib.parse.unquote(sys.argv[1]))' "$job")
  case "$dec" in *"$name"*) ;; *) continue ;; esac
  if [ "${mode%+*}" = appliquer ]; then
    enc=$(python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1],safe=""))' "$job")
    jk -X POST -H "$crumb" "http://$ipj:8080/job/padel365/job/$enc/doDelete" -o /dev/null; echo "  supprimé : job $dec"
  else echo "  à supprimer : job $dec"; fi
done
fi
echo "SonarQube"
if [ -z "$ips" ]; then echo "  ARRÊTÉ : rien vérifié. Démarrez l'usine, puis relancez ce script."; exit 0; fi
for key in $(sq "projects/search?q=$name&ps=100" | python3 -c 'import json,sys;[print(c["key"]) for c in json.load(sys.stdin)["components"]]'); do
  case "$key" in *"$name"*) ;; *) continue ;; esac
  if [ "${mode%+*}" = appliquer ]; then sq projects/delete -X POST -d "project=$key"; echo "  supprimé : projet $key"; else echo "  à supprimer : projet $key"; fi
done
for tok in $(sq "user_tokens/search?login=$name" | python3 -c 'import json,sys;[print(t["name"]) for t in json.load(sys.stdin).get("userTokens",[])]'); do
  if [ "${mode%+*}" = appliquer ]; then sq user_tokens/revoke -X POST -d "login=$name" --data-urlencode "name=$tok"; echo "  supprimé : jeton $tok"; else echo "  à supprimer : jeton $tok"; fi
done
SH
)
printf '%s\n' "$SONAR_MDP" | ssh "${SSH_OPTS[@]}" ubuntu@"$IP_CI" "sudo bash -c $(printf %q "$CI") _ $MODE $PRENOM"

[ "$MODE" = essai ] && echo "== Essai seulement : rien n'a été supprimé. Pour appliquer : bash $(basename "$0") $PRENOM --appliquer"
exit 0
