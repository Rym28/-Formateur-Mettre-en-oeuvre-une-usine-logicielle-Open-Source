# Corrigé formateur — Atelier 05 : OpenTofu et Ansible

> Confidentiel. Chapitre 6, objectif 5. Durée : **30 min** (version guidée : le stagiaire écrit `main.tf` et `socle.yml`, tout le reste est fourni).

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 4 min | Étape 0 et « Avant de commencer » |
| 7 min | Exercice 1 : lire les fichiers fournis, écrire `main.tf` |
| 8 min | Exercice 2 : `source preparer.sh`, `fmt` → `apply`, balises dans la console |
| 8 min | Exercice 3 : inventaire généré, `ping`, playbook, connexion avec le compte créé |
| 3 min | Exercice 4 : détruire |

Version guidée, limitée à trois objectifs : écrire les fichiers OpenTofu, exécuter `plan` et `apply`, appliquer une configuration de base avec Ansible. La version complète (`???` à compléter, saisie des `TF_VAR_…` à la main, idempotence, passage à 3 machines, `--check --diff`) est l'[Atelier 05 bis](../05-bis-IaC-OpenTofu-Ansible-complet/README.md), sur la branche `pratique-6.1-depart`.

**En résumé :** le temps du stagiaire va aux deux fichiers qui portent les notions (`main.tf`, `socle.yml`) et aux deux commandes clés (`plan`, `apply`) ; le reste est fourni par la branche.

## Préparation

Branche **`pratique-6.2-depart`** (créée le 10 décembre 2026, protégée comme les autres `pratique-*`). Par rapport à `pratique-6.1-depart`, le dossier [depart](depart/) fournit :

* `infra/variables.tf` complet (avec `nb_nodes` et `instance_type`), `infra/outputs.tf` (sortie `ips`), `infra/formation.tfvars` (`env = "dev"`, `nb_nodes = 2`) ;
* `infra/preparer.sh` : crée la clé `~/.ssh/padel365` et la passphrase `~/.padel365-passphrase` (600) si elles manquent, exporte les trois `TF_VAR_…` et `ANSIBLE_PRIVATE_KEY_FILE`, crée `backend_override.tf` (état local) ;
* `infra/main.tf` et `ansible/socle.yml` réduits à un commentaire : ce sont les deux fichiers que le stagiaire écrit.

`construire-depots.py` (Atelier 00) construit la branche à partir de ce dossier ; sa référence est dans `reference-branches.txt`.

## Solutions

Dossier [solution](solution/) : projet complet et autonome, vérifiable tel quel (`cd solution/infra && tofu init -backend=false && tofu validate`). `main.tf` et `socle.yml` sont identiques à l'annexe de l'énoncé (sauf `admin: lea` au lieu de `<prenom>`).

## Corrigé, exercice par exercice

### Étape 0 : préparer le terminal

```bash
ssh bootstrap                                         # depuis AWS CloudShell
git clone "$GITLAB_URL/padel365/padel365.git" ~/padel365   # « already exists » : déjà cloné, on continue
cd ~/padel365
git fetch origin                                      # récupère pratique-6.2-depart
git switch pratique-6.2-depart
ls infra ansible
```

**On doit voir :** dans `infra/`, `formation.tfvars`, `main.tf`, `modules`, `outputs.tf`, `preparer.sh`, `variables.tf`, `versions.tf` ; dans `ansible/`, `ansible.cfg`, `cles`, `inventaire.example`, `requirements.yml`, `socle.yml`.

**Si ça bloque :** `git switch` refuse (`invalid reference`) → `git fetch origin` oublié. Fichiers modifiés d'un essai précédent → « Repartez de zéro » de l'énoncé.

### Exercice 1 : écrire l'infrastructure

**Étape 1 : lire ce qui est fourni**

1. **Entrées du module `vpc`** (ses blocs `variable`) : `nom`, `cidr`, `cidr_admin`. **Sorties** (ses blocs `output`) : `vpc_id`, `subnet_id`, `security_group_id`.
   *Explication :* un module est une boîte. On lui donne des entrées quand on l'appelle (`module "reseau" { nom = … }`), on lit ses sorties ensuite (`module.reseau.subnet_id`), sans savoir comment il fabrique le réseau.

**Étape 2 : écrire `main.tf`** : un seul bloc à recopier (provider et étiquettes, module, image, clé, machines). À faire lire dans le tableau : `resource` crée, `data` lit, `module` réutilise ; les références (`var.nb_nodes`, `data.aws_ami.ubuntu.id`, `module.reseau.subnet_id`, `aws_key_pair.formation.key_name`) donnent l'ordre de création.

**Erreurs fréquentes :** contenu collé à la suite du commentaire au lieu de le remplacer (sans conséquence) ; accolade perdue au collage → `tofu validate` donne le fichier et la ligne.

### Exercice 2 : planifier et appliquer

**Étape 1 : préparer le terminal**

```bash
cd ~/padel365/infra
source preparer.sh        # Prêt : clé SSH, passphrase et adresse autorisée (x.x.x.x/32).
```

*Explication :* la clé, l'adresse autorisée et la passphrase ne vont jamais dans Git ; le script les donne à OpenTofu sous forme de variables `TF_VAR_…`. Insister sur `source` : lancé avec `bash preparer.sh`, le script exporterait les variables dans un sous-shell, perdu à la fin.

**Étape 2 : de l'initialisation à l'application**

```bash
tofu fmt                                               # rien, ou les fichiers réalignés
tofu init                                              # OpenTofu has been successfully initialized!
tofu validate                                          # Success! The configuration is valid.
tofu plan -var-file=formation.tfvars -out=plan.tfplan  # Plan: 9 to add, 0 to change, 0 to destroy.
tofu apply plan.tfplan                                 # Apply complete! Resources: 9 added
tofu output                                            # ips = [ "…", "…" ]
```

1. **`Plan: 9 to add`**, dont **6** lignes `# module.reseau…` : VPC, sous-réseau, passerelle Internet, table de routage, son association, groupe de sécurité. Les 3 autres : la paire de clés et les 2 machines.
   *Explication :* un seul bloc `module` écrit, six ressources créées : c'est l'intérêt de réutiliser du code.
2. **`plan` ou `apply` ?** `tofu plan` compare le code, l'état et AWS, et **montre** ce qui serait fait, sans rien toucher. `tofu apply plan.tfplan` **exécute** exactement ce plan enregistré.
   *Explication :* on relit le plan (en équipe, dans la Merge Request) avant d'agir ; `-out=plan.tfplan` garantit que rien d'autre ne sera fait entre la relecture et l'application.

**Si ça bloque :** `No value for required variable` → `source preparer.sh` pas lancé dans ce terminal.

**Étape 3 : voir le résultat dans AWS** : `padel365-dev-1` et `padel365-dev-2` dans la liste ; onglet **Balises** : `projet`, `environnement`, `centre_cout`, `gere_par`, `Name`.

1. **D'où vient `centre_cout` ?** Du bloc `default_tags` du provider : il est posé sur **toutes** les ressources que le provider crée (machines, disques, clé, VPC…). Le `Name`, lui, vient du bloc `aws_instance`.

### Exercice 3 : écrire le playbook Ansible

**Étape 1 : l'inventaire**

```bash
cd ~/padel365/ansible
{ echo "[nodes]"; tofu -chdir=../infra output -json ips | jq -r '.[]'; } > inventaire
cat inventaire                                 # [nodes] puis les deux IP
ansible nodes -m ping                          # SUCCESS / pong pour chaque machine
```

*Explication :* l'inventaire est écrit à partir de la sortie `ips` d'OpenTofu : OpenTofu crée les machines, Ansible les retrouve sans recopie à la main. Le `ping` d'Ansible vérifie la connexion SSH et Python, pas le réseau.

**Si ça bloque :** inventaire réduit à `[nodes]` → nouveau terminal sans `source preparer.sh` (l'état chiffré est illisible) ; `UNREACHABLE` → machine qui démarre (attendre une minute), ou IP changées après un redémarrage du Learner Lab (`tofu apply -refresh-only`, puis recréer l'inventaire).

**Étape 2 : les paquets et le compte**

```bash
cp ~/.ssh/padel365.pub cles/<prenom>.pub
micro socle.yml                                # contenu remplacé par le playbook de l'énoncé
ansible-playbook socle.yml --syntax-check      # playbook: socle.yml
ansible-playbook socle.yml                     # PLAY RECAP : ok=4 changed=3 par machine
```

**Étape 3 : vérifier le résultat**

```bash
ssh -i ~/.ssh/padel365 <prenom>@<IP>
id                                             # groups=…,27(sudo)
exit
```

1. **`changed=3`** par machine : les paquets, le compte et la clé. `changed` : Ansible a **modifié** la machine pour l'amener à l'état voulu ; `ok` : elle y était déjà (ici `Gathering Facts`, d'où `ok=4`).
   *Explication :* chaque tâche décrit un état voulu, pas une action. À l'oral, si la question vient : relancer le playbook donnerait `changed=0` (l'idempotence, travaillée dans l'Atelier 05 bis).

### Exercice 4 : détruire

```bash
cd ~/padel365/infra
source preparer.sh
tofu destroy -var-file=formation.tfvars        # répondre yes : Destroy complete! Resources: 9 destroyed.
tofu state list                                # rien : l'état est vide
```

1. **Comment OpenTofu sait-il quoi détruire ?** Il ne détruit que les ressources de **son** état, celles qu'il a créées depuis ce dossier. `bootstrap`, le cluster et l'usine n'y ont jamais été.

Ne laisser repartir personne sans destroy : vérifier dans la console qu'il ne reste aucune machine `padel365-dev` en cours d'exécution.

## Testé

**Version guidée (branche `pratique-6.2-depart`) rejouée le 10 décembre 2026** (compte `testeur`, clé et passphrase supprimées avant le test) : `main.tf` et `socle.yml` reconstitués uniquement à partir des blocs de l'énoncé ; `source preparer.sh` crée la clé et la passphrase (600) et `backend_override.tf` ; `fmt` (rien), `init`, `validate` OK ; `Plan: 9 to add` dont 6 `module.reseau` ; `Apply complete! Resources: 9 added`, 2 IP. **Dans un nouveau terminal**, `source preparer.sh` suffit : inventaire généré (`[nodes]` + 2 IP), `ping` SUCCESS, `--syntax-check` OK, `PLAY RECAP` `ok=4 changed=3` sur chaque machine, `ssh testeur@…` puis `id` : `27(sudo)`. Nouveau terminal encore : `Destroy complete! Resources: 9 destroyed.`, état vide, aucune machine active. Remarque intégrée à l'énoncé : les machines d'un essai précédent restent listées (terminées) environ une heure.

Rejeux de la version précédente (05 bis), pour mémoire :

**Version allégée rejouée le 10 décembre 2026** (`testeur`, branche `pratique-6.1-depart`) : fichiers reconstitués uniquement à partir des blocs de l'énoncé, identiques à l'annexe ; `fmt`, `init`, `validate` OK ; `Plan: 9 to add` dont 6 `module.reseau` ; `Apply complete! Resources: 9 added`, 2 IP ; balises `projet`, `environnement`, `centre_cout = CC-1042`, `gere_par` sur `padel365-dev-2` ; `ping` SUCCESS ; `--syntax-check` OK ; `PLAY RECAP` `ok=4 changed=3` sur chaque machine ; `ssh testeur@…` puis `id` : `27(sudo)` ; `Destroy complete! Resources: 9 destroyed.`, état vide, machines `terminated`.

**Rejoué le 7 décembre 2026, après allègement** (fichiers de [solution/](solution/), sans boucle ni handler) : `validate` OK ; `apply` : 9 ressources, 2 IP ; replan `No changes`. Ansible : `ping` SUCCESS ; `changed=3` (paquets, compte, clé) puis `changed=0` ; `--check --diff` annonce `tree` (`changed=1`) sans l'installer ; `ssh` avec le compte `lea` : `groups=…,27(sudo)`. `Destroy complete! Resources: 9 destroyed.`

**Rejoué le 7 décembre 2026, fichiers de l'annexe** (identiques à [solution/](solution/)) : `tofu fmt -check` OK, `validate` OK, `--syntax-check` OK ; `apply` à 2 machines ; `nb_nodes = 3` : `Plan: 1 to add, 0 to change, 0 to destroy` (seule `node[2]`, `padel365-dev-3`), `apply` : 1 added, 3 IP ; retour à 2 : `Plan: 0 to add, 0 to change, 1 to destroy`, `apply` : 1 destroyed ; `Destroy complete! Resources: 9 destroyed.`

Rejeu complet précédent (même jour, compte `testeur2`, version avec durcissement SSH) : `Plan: 9 to add` dont 6 `module.reseau` ; `nb_nodes=5` refusé ; `centre_cout = CC-1042` sur la clé, les volumes, le VPC, la passerelle ; état chiffré (`encrypted_data`) ; état vide après destroy, machines `terminated`.

Rejeu précédent : 5 décembre 2026 (compte `adam`), mêmes résultats.

Points relevés lors de ce passage :

* L'énoncé faisait simuler `htop`, **déjà présent** dans l'image Ubuntu 24.04 : `--check` n'annonçait aucun changement. Remplacé par `tree`, absent de l'image.
* Après un redémarrage du Learner Lab, les machines ont de nouvelles IP : `tofu plan` affiche `Changes to Outputs`, et l'inventaire tiré de `tofu output` est périmé. Parade ajoutée dans les indices : `tofu apply -refresh-only`.
* Dans un nouveau terminal, `tofu output` échoue (`Failed to request input … passphrase_etat`) tant que les `export` ne sont pas refaits : l'état est chiffré.

## Points de vigilance

* Nouveau terminal : refaire `cd ~/padel365/infra` et `source preparer.sh` (sans lui, l'état chiffré est illisible).
* `bash preparer.sh` au lieu de `source preparer.sh` : les variables ne restent pas dans le terminal.
* Indentation YAML : deux espaces par niveau ; une tabulation casse le playbook.
* Compte AWS : vérifier qu'il ne reste aucune instance `padel365-dev` en cours d'exécution.
