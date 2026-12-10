# Corrigé formateur — Atelier 05 : OpenTofu et Ansible

> Confidentiel. Chapitre 6, objectif 5. Durée : **45 min** (tout le code est donné : le stagiaire le recopie).

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 5 min | Étape 0 et lecture |
| 12 min | Exercice 1 : recopier le code OpenTofu |
| 12 min | Exercice 2 : `plan`, `apply`, résultat dans AWS |
| 12 min | Exercice 3 : inventaire, playbook, connexion avec le compte créé |
| 4 min | Exercice 4 : détruire |

Version allégée : tout le code est donné, et l'atelier se limite à trois objectifs (écrire les fichiers OpenTofu, exécuter `plan` et `apply`, appliquer une configuration de base avec Ansible). La version précédente, avec les `???` à compléter, l'idempotence (replan `No changes`, second passage `changed=0`), le passage à 3 machines et `--check --diff`, est l'[Atelier 05 bis](../05-bis-IaC-OpenTofu-Ansible-complet/README.md).

Aider en renvoyant aux rubriques « Si ça bloque » ci-dessous.

## Préparation

Branche `pratique-6.1-depart`, la même que pour l'Atelier 05 bis (fichiers presque vides : le stagiaire y recopie les blocs donnés). Pour la reconstruire : à partir de `main`, remplacer `infra/main.tf`, `infra/variables.tf`, `infra/outputs.tf` et `ansible/socle.yml` par ceux du dossier [depart](depart/), et supprimer `infra/*.tfvars`.

## Solutions

Dossier [solution](solution/) : un projet **complet et autonome** (fichiers fournis par la branche de départ, plus ceux recopiés par le stagiaire). Il se vérifie tel quel : `cd solution/infra && tofu init -backend=false && tofu validate`. Les fichiers `main.tf`, `variables.tf`, `outputs.tf`, `formation.tfvars` et `socle.yml` sont identiques à ceux de l'annexe de l'énoncé (sauf `admin: lea` au lieu de `<prenom>`) ; les deux variables ajoutées par le stagiaire sont à la fin de `variables.tf`.

## Corrigé, exercice par exercice

Pour chaque étape : **les commandes** (toutes données dans l'énoncé, avec ce qu'elles font), **ce qu'on doit voir**, puis **les réponses** aux questions, expliquées comme on les dit au groupe. Fichiers complets : [solution/](solution/), identiques à l'annexe de l'énoncé.

### Étape 0 : préparer le terminal

```bash
ssh bootstrap                                         # depuis AWS CloudShell : ouvre une session sur bootstrap
git clone "$GITLAB_URL/padel365/padel365.git" ~/padel365   # « already exists » : déjà cloné, on continue
cd ~/padel365                                         # entre dans le dépôt
git fetch origin                                      # récupère les branches à jour depuis GitLab
git switch pratique-6.1-depart                        # se place sur la branche de départ de l'atelier
ls infra ansible                                      # le code OpenTofu (infra) et le code Ansible (ansible)
```

**On doit voir :** dans `infra/`, `versions.tf`, `variables.tf`, `main.tf`, `outputs.tf` et le dossier `modules/` ; dans `ansible/`, `ansible.cfg`, `cles/`, `inventaire.example`, `socle.yml`.

**Si ça bloque :** `git switch` refuse (`invalid reference`) → le `git fetch origin` a été oublié. `git clone` demande un mot de passe → c'est le jeton GitLab de l'Atelier 00.

### Exercice 1 : écrire l'infrastructure

**Étape 1 : comprendre ce qui est fourni**

```bash
cd ~/padel365/infra                                    # dossier OpenTofu
cat versions.tf variables.tf main.tf outputs.tf        # les fichiers du projet
cat modules/vpc/variables.tf modules/vpc/outputs.tf    # les entrées, puis les sorties du module réseau
```

1. **Entrées du module `vpc`** : ce sont ses blocs `variable` (fichier `modules/vpc/variables.tf`) : `nom`, `cidr`, `cidr_admin`. **Sorties** : ses blocs `output` (fichier `modules/vpc/outputs.tf`) : `vpc_id`, `subnet_id`, `security_group_id`.
   *Explication :* un module, c'est une boîte. On lui donne des entrées quand on l'appelle (`module "reseau" { nom = … }`), et on lit ses sorties ensuite (`module.reseau.subnet_id`). On n'a pas besoin de savoir comment il fabrique le réseau.
2. **Variables sans `default`** : `env`, `cle_ssh_publique`, `cidr_admin` et `passphrase_etat`. Seule `region` a une valeur par défaut (`us-east-1`).
   *Explication :* sans défaut, OpenTofu ne peut pas deviner la valeur : il faut la lui donner à l'exécution, sinon il la demande ou s'arrête (`No value for required variable`). « Pas de défaut » ne veut donc pas dire « facultative » : au contraire, la valeur est **obligatoire**. Chacune est fournie au bon endroit :

    | Variable | Pourquoi pas de valeur par défaut | Fournie par |
    | :--- | :--- | :--- |
    | `env` | elle change d'un environnement à l'autre (dev, recette, prod) | `formation.tfvars` (exercice 1, étape 3) |
    | `cle_ssh_publique` | propre à chaque stagiaire | `export TF_VAR_cle_ssh_publique=…` (exercice 2, étape 1) |
    | `cidr_admin` | propre à chaque stagiaire (l'IP de son bootstrap) | `export TF_VAR_cidr_admin=…` |
    | `passphrase_etat` | secrète : jamais dans un fichier | `read -s` puis `export TF_VAR_passphrase_etat` |

**Étape 2 : étiqueter toutes les ressources** (`micro main.tf`) : le bloc `provider` est donné, avec `projet = "padel365"` et `centre_cout = "CC-1042"`.

*Explication :* les étiquettes écrites une seule fois dans `default_tags` du provider sont posées sur **toutes** les ressources créées par ce provider. On le vérifiera dans la console AWS à l'exercice 2. Les valeurs texte sont entre guillemets ; `var.env` ne l'est pas, car c'est une variable.

**Étape 3 : recopier les blocs fournis** : rien à compléter. Le stagiaire recopie le module `reseau`, l'image Ubuntu (`data`) et la paire de clés dans `main.tf`, la sortie `ips` dans `outputs.tf`, et crée `formation.tfvars` (`env = "dev"`, `nb_nodes = 2`).

1. **Pourquoi `cidr_admin` et `passphrase_etat` ne vont-elles pas dans `formation.tfvars` ?** `formation.tfvars` est versionné dans Git et partagé par toute l'équipe. `cidr_admin` est **personnelle** (l'IP du bootstrap de chacun) et `passphrase_etat` est **secrète**. Elles passent donc par des variables d'environnement `TF_VAR_…`, qui restent dans le terminal et n'entrent jamais dans Git.

**Étape 4 : déclarer les variables et les machines** : les deux variables (`nb_nodes`, `instance_type`) et la ressource `aws_instance.node` sont données. À faire lire : `count = var.nb_nodes` (une variable), `ami = data.aws_ami.ubuntu.id` (une source de données), `key_name = aws_key_pair.formation.key_name` (une ressource), `subnet_id = module.reseau.subnet_id` (une sortie de module).

*Explication :* c'est le tableau des références qui suit le bloc dans l'énoncé. Grâce à ces références, OpenTofu sait que la machine dépend de l'image, de la clé et du réseau : il les crée d'abord, sans qu'on écrive l'ordre nulle part.

**Erreurs fréquentes :** bloc recopié dans le mauvais fichier (variables dans `main.tf`), bloc collé à l'intérieur d'un autre (accolade fermante oubliée) → `tofu validate` signale le fichier et la ligne.

### Exercice 2 : planifier et appliquer

**Étape 1 : fournir les valeurs personnelles**

```bash
ssh-keygen -t ed25519 -f ~/.ssh/padel365 -N "" -C "padel365-<prenom>"   # crée la paire de clés des machines (sans phrase de passe)
cat ~/.ssh/padel365.pub                       # la clé publique : une ligne ssh-ed25519 AAAA…
curl https://checkip.amazonaws.com            # l'adresse publique de bootstrap
export TF_VAR_cle_ssh_publique="ssh-ed25519 AAAA… padel365-<prenom>"   # la ligne affichée par cat
export TF_VAR_cidr_admin="<adresse affichée>/32"   # /32 : cette seule adresse
read -s TF_VAR_passphrase_etat                # taper 16 caractères au moins, puis Entrée (rien ne s'affiche)
export TF_VAR_passphrase_etat                 # la rend visible pour OpenTofu
micro backend_override.tf                     # contenu : terraform { backend "local" {} }
```

*Explication :* une variable `TF_VAR_nom` est lue automatiquement par OpenTofu comme la variable `nom`. `backend_override.tf` remplace, pour l'atelier, le backend GitLab partagé de `versions.tf` par un état local sur `bootstrap` : chacun a le sien, sans gêner les autres.

**Si ça bloque :** dans un nouveau terminal, les `export` sont perdus : il faut refaire `cd ~/padel365/infra` et les trois `TF_VAR_…`, avec **la même** passphrase, sinon l'état chiffré est illisible.

**Étape 2 : de l'initialisation à l'application**

```bash
tofu fmt                                               # met le code en forme (réaligne les = et les commentaires)
tofu init                                              # télécharge le provider AWS, prépare le dossier
tofu validate                                          # vérifie syntaxe et références, sans contacter AWS
tofu plan -var-file=formation.tfvars -out=plan.tfplan  # calcule ce qui sera créé, l'enregistre
tofu apply plan.tfplan                                 # applique exactement ce plan (pas de question)
tofu output                                            # affiche les IP des machines
```

**On doit voir :** `fmt` affiche les noms des fichiers qu'il a reformatés (ou rien) ; `init` : `OpenTofu has been successfully initialized!` ; `validate` : `Success! The configuration is valid.` ; le plan : `Plan: 9 to add, 0 to change, 0 to destroy.` ; l'apply : `Apply complete! Resources: 9 added` puis deux IP.

1. **`Plan: 9 to add`**, dont **6** lignes `# module.reseau…` : le VPC, le sous-réseau, la passerelle Internet, la table de routage, son association et le groupe de sécurité. Les 3 autres : la paire de clés et les 2 machines.
   *Explication :* le stagiaire a écrit un seul bloc `module`, mais il crée 6 ressources : c'est l'intérêt d'un module, réutiliser du code déjà écrit.
2. **`plan` ou `apply` ?** `tofu plan` compare le code, l'état et AWS, et **montre** ce qui serait créé, modifié ou détruit, sans rien toucher. `tofu apply plan.tfplan` **exécute** ce plan enregistré, exactement : ce qui a été relu est ce qui est appliqué.
   *Explication :* c'est la sécurité de l'IaC. On relit le plan (en équipe, dans la Merge Request) avant d'agir, et `-out=plan.tfplan` garantit que rien d'autre ne sera fait entre la relecture et l'application.

**Étape 3 : voir le résultat dans AWS**

```bash
aws ec2 describe-tags --region us-east-1 --filters Name=key,Values=Name Name=resource-type,Values=instance --output table   # les machines du compte, par nom
```

Puis console AWS : EC2 → Instances, filtre `padel365`, cocher une machine, onglet **Balises**.

**On doit voir :** dans la liste, `padel365-dev-1` et `padel365-dev-2` à côté de bootstrap, du cluster et de l'usine.

1. **D'où vient `centre_cout` ?** Du bloc `default_tags` du provider (exercice 1, étape 2). On ne l'a pas écrit dans `aws_instance`, mais le provider le pose sur **toutes** les ressources qu'il crée : machines, disques, clé, VPC… Le `Name`, lui, vient du bloc `aws_instance`.

**Si ça bloque :** les machines ont redémarré avec le Learner Lab et ont de nouvelles IP (`tofu output` donne les anciennes) : `tofu apply -refresh-only -var-file=formation.tfvars` met l'état à jour sans rien modifier dans AWS.

### Exercice 3 : écrire le playbook Ansible

**Étape 1 : l'inventaire**

```bash
cd ~/padel365/ansible                          # dossier Ansible
tofu -chdir=../infra output ips                # les IP des machines, lues dans l'état OpenTofu
micro inventaire                               # [nodes], puis une IP par ligne
export ANSIBLE_PRIVATE_KEY_FILE=~/.ssh/padel365   # la clé privée qu'Ansible utilisera
ansible nodes -m ping                          # le module ping sur tout le groupe nodes
```

Contenu de `inventaire` :

```ini
[nodes]
<IP de la machine 1>
<IP de la machine 2>
```

**On doit voir :** `SUCCESS` et `"ping": "pong"` pour chaque machine.

*Explication :* l'inventaire est la liste des machines, rangées en groupes (`[nodes]`). `ansible.cfg` (fourni) dit à Ansible où le trouver et quel compte utiliser (`ubuntu`). Le `ping` d'Ansible n'est pas un ping réseau : il vérifie la connexion SSH et la présence de Python.

**Si ça bloque (`UNREACHABLE`) :** machine encore en démarrage (attendre une minute) ; `export` de la clé oublié ; `cidr_admin` faux au moment de l'`apply` (le pare-feu refuse) ; IP périmées après un redémarrage du Learner Lab.

**Étape 2 : les paquets et le compte**

```bash
cp ~/.ssh/padel365.pub cles/<prenom>.pub       # la clé publique, là où le playbook la cherche
micro socle.yml                                # remplacer le contenu par le playbook donné, <prenom> remplacé
ansible-playbook socle.yml --syntax-check      # vérifie la syntaxe, sans se connecter
ansible-playbook socle.yml                     # applique le playbook sur le groupe
```

**On doit voir :** `--syntax-check` affiche `playbook: socle.yml` ; puis chaque tâche est `changed` (jaune) et le résumé `PLAY RECAP` indique `ok=4  changed=3` par machine.

**Si ça bloque :** `ERROR! … mapping values are not allowed` ou `did not find expected key` → indentation YAML (deux espaces par niveau, pas de tabulation). `could not locate file in lookup: cles/lea.pub` → le `cp` de la clé est oublié, ou le prénom diffère entre `admin:` et le nom du fichier.

**Étape 3 : vérifier le résultat**

```bash
ssh -i ~/.ssh/padel365 <prenom>@<IP>           # connexion avec le compte créé par Ansible
id                                             # sur la machine : groups=…,27(sudo)
exit                                           # retour sur bootstrap
```

1. **`changed=3`** par machine : les paquets, le compte et la clé SSH. `changed` signifie qu'Ansible a **modifié** la machine pour l'amener à l'état voulu ; `ok` signifie qu'elle y était déjà (ici, la tâche `Gathering Facts`, d'où `ok=4`).
   *Explication :* chaque tâche décrit un **état voulu**, pas une action. À l'oral, si la question vient : relancer le playbook donnerait `changed=0`, puisque tout est déjà conforme (c'est l'idempotence, travaillée dans l'Atelier 05 bis).

### Exercice 4 : détruire

```bash
cd ~/padel365/infra                            # dossier OpenTofu
tofu destroy -var-file=formation.tfvars        # liste ce qui sera détruit, puis répondre yes
tofu state list                                # n'affiche plus rien : l'état est vide
```

**On doit voir :** `Destroy complete! Resources: 9 destroyed.` ; dans la console AWS, les machines passent à **Résilié(e)**.

1. **Comment OpenTofu sait-il quoi détruire ?** Il ne détruit que les ressources de **son** état, celles qu'il a créées depuis ce dossier. `bootstrap`, le cluster et l'usine n'ont jamais été dans cet état : il n'y touche pas.

**Si ça bloque :** `destroy` redemande des valeurs ou échoue à lire l'état → nouveau terminal : refaire les trois `export TF_VAR_…` avec la même passphrase. Ne jamais laisser un stagiaire repartir sans destroy : vérifier dans la console qu'il ne reste aucune machine `padel365` en cours d'exécution.

## Testé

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

* Nouveau terminal : variables perdues, état illisible sans la passphrase.
* Indentation YAML : deux espaces par niveau ; une tabulation casse le playbook.
* Compte AWS : vérifier qu'il ne reste aucune instance `padel365`.
