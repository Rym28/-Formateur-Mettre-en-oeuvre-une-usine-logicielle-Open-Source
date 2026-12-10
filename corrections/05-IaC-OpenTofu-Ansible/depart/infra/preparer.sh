# Prépare le terminal pour l'Atelier 05. À lancer dans ~/padel365/infra avec :
#   source preparer.sh
# Relançable sans risque : à refaire dans chaque nouveau terminal.

# 1. La paire de clés SSH des machines (créée une seule fois)
[ -f ~/.ssh/padel365 ] || ssh-keygen -q -t ed25519 -f ~/.ssh/padel365 -N "" -C "padel365"

# 2. La passphrase de l'état chiffré (créée une seule fois, lisible par vous seul)
if [ ! -s ~/.padel365-passphrase ]; then
  (umask 077; openssl rand -hex 16 > ~/.padel365-passphrase)
fi

# 3. Les trois valeurs qui ne vont pas dans Git, lues par OpenTofu (TF_VAR_<nom>)
export TF_VAR_cle_ssh_publique="$(cat ~/.ssh/padel365.pub)"
export TF_VAR_cidr_admin="$(curl -s https://checkip.amazonaws.com)/32"
export TF_VAR_passphrase_etat="$(cat ~/.padel365-passphrase)"

# 4. La clé privée qu'Ansible utilisera pour se connecter aux machines
export ANSIBLE_PRIVATE_KEY_FILE=~/.ssh/padel365

# 5. L'état reste sur bootstrap (au lieu du backend GitLab partagé de versions.tf)
D="$(dirname "${BASH_SOURCE[0]}")"
[ -f "$D/backend_override.tf" ] || printf 'terraform {\n  backend "local" {}\n}\n' > "$D/backend_override.tf"

echo "Prêt : clé SSH, passphrase et adresse autorisée ($TF_VAR_cidr_admin)."
