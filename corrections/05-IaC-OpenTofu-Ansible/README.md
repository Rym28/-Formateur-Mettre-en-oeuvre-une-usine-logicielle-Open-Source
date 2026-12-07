# Corrigé formateur — Atelier 05 : OpenTofu et Ansible

> Confidentiel. Chapitre 6, objectif 5. Durée : **60 min** (le stagiaire écrit tout).

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 5 min | Étape 0 et lecture |
| 20 min | Exercice 1 : écriture OpenTofu |
| 12 min | Exercice 2 |
| 20 min | Exercice 3 : écriture du playbook |
| 3 min | Exercice 4 |

Retard ? Faire sauter l'étape 4 de l'exercice 3. Aider en renvoyant à l'indice suivant, pas à la solution.

## Préparation

Branche `pratique-6.1-depart` : à partir de `main`, remplacer `infra/main.tf`, `infra/variables.tf`, `infra/outputs.tf` et `ansible/socle.yml` par ceux du dossier [depart](depart/), et supprimer `infra/*.tfvars`.

## Solutions

Dossier [solution](solution/) : un projet **complet et autonome** (fichiers fournis par la branche de départ, plus ceux complétés par le stagiaire). Il se vérifie tel quel : `cd solution/infra && tofu init -backend=false && tofu validate`. Les deux variables ajoutées par le stagiaire sont à la fin de `variables.tf` (`nb_nodes`, `instance_type`).

## Corrigé, exercice par exercice

Pour chaque étape : les commandes, puis les réponses. Les lignes marquées **(à trouver)** ne sont pas dans l'énoncé : le stagiaire les construit avec les indices. Fichiers complets : [solution/](solution/) (aussi en annexe de l'énoncé).

### Étape 0 : préparer le terminal

```bash
ssh bootstrap
git clone "$GITLAB_URL/padel365/padel365.git" ~/padel365
cd ~/padel365
git fetch origin
git switch pratique-6.1-depart
ls infra ansible
```

### Exercice 1 : écrire l'infrastructure

**Étape 1 : comprendre ce qui est fourni**

```bash
cd ~/padel365/infra
cat versions.tf variables.tf main.tf outputs.tf
cat modules/vpc/variables.tf modules/vpc/outputs.tf
```

1. Entrées (blocs `variable` de `modules/vpc/variables.tf`) : `nom`, `cidr`, `cidr_admin`. Sorties (blocs `output` de `modules/vpc/outputs.tf`) : `vpc_id`, `subnet_id`, `security_group_id`.
2. Quatre variables n'ont **pas** de ligne `default = …` : `env`, `cle_ssh_publique`, `cidr_admin` et `passphrase_etat`. Seule `region` en a une (`us-east-1`). Conséquence : OpenTofu ne peut pas deviner leur valeur, il faut la lui donner à l'exécution, sinon il la demande ou s'arrête (`No value for required variable`). Dans l'atelier, chacune est fournie au bon endroit :

    | Variable | Pourquoi pas de valeur par défaut | Fournie par |
    | :--- | :--- | :--- |
    | `env` | elle change d'un environnement à l'autre (dev, recette, prod) | `formation.tfvars` (exercice 1, étape 6) |
    | `cle_ssh_publique` | propre à chaque stagiaire | `export TF_VAR_cle_ssh_publique=…` (exercice 2, étape 1) |
    | `cidr_admin` | propre à chaque stagiaire (l'IP de son bootstrap) | `export TF_VAR_cidr_admin=…` |
    | `passphrase_etat` | secrète : jamais dans un fichier | `read -s` puis `export TF_VAR_passphrase_etat` |

    À faire dire au stagiaire : « pas de défaut » ne veut pas dire « facultative », au contraire, c'est une valeur **obligatoire**.
3. `encryption` chiffre l'état avec une clé dérivée de la passphrase (`pbkdf2`, `aes_gcm`).

**Étapes 2 à 6 : écrire le code** : [solution/infra/main.tf](solution/infra/main.tf), [variables.tf](solution/infra/variables.tf) (les deux dernières variables), [outputs.tf](solution/infra/outputs.tf), [formation.tfvars](solution/infra/formation.tfvars). L'étape 4 (`data "aws_ami"` et `aws_key_pair`) est **donnée prête**. À l'étape 5, les variables et la machine sont des squelettes où les lignes difficiles sont écrites (validation, références au module, disque, `Name` avec `count.index`) : le stagiaire complète 3 `???` dans `variables.tf` (`number`, `string`, `t3.small`) et 4 dans `main.tf` (`var.nb_nodes`, `data.aws_ami.ubuntu.id`, `var.instance_type`, `aws_key_pair.formation.key_name`). Il écrit seul le provider, l'appel du module, la sortie et les valeurs.

1. `cidr_admin` (l'IP de bootstrap) est personnelle et `passphrase_etat` est secrète : ni l'une ni l'autre ne va dans un fichier versionné ; elles passent par `TF_VAR_…`.
2. Réseau (module) et clé d'abord, machines ensuite. L'ordre n'est écrit nulle part : OpenTofu le déduit des références (`module.reseau.subnet_id`, `aws_key_pair.formation.key_name`).

### Exercice 2 : planifier et appliquer

**Étape 1 : valeurs personnelles** : commandes données (`ssh-keygen`, `cat`, `curl`, trois `export TF_VAR_…`, `read -s`), puis `backend_override.tf`.

**Étape 2 : de l'initialisation à l'application**

```bash
tofu fmt                                                   # (à trouver)
tofu init                                                  # (à trouver)
tofu validate                                              # (à trouver)
tofu plan -var-file=formation.tfvars -out=plan.tfplan      # (à trouver)
tofu apply plan.tfplan                                     # (à trouver)
tofu output                                                # (à trouver)
tofu plan -var-file=formation.tfvars -var nb_nodes=5       # question 3
```

1. `Plan: 9 to add` : 6 lignes `# module.reseau…` (VPC, sous-réseau, passerelle Internet, table de routage, association, groupe de sécurité), plus la clé et les 2 machines.
2. AWS attribue l'IP publique au démarrage de la machine, donc après l'`apply` : OpenTofu ne peut pas la connaître avant.
3. Refus : `Error: Invalid value for variable … nb_nodes doit être compris entre 1 et 3.` Le `plan` a déjà lu AWS (image Ubuntu, zones : il affiche même `Plan: 7 to add`), mais il s'arrête sur l'erreur : aucun plan utilisable, rien n'est créé. C'est le rôle de la contrainte : refuser une valeur absurde avant toute création.

**Étape 3 : idempotence, étiquettes**

```bash
tofu plan -var-file=formation.tfvars                       # (à trouver) No changes
tofu plan -var-file=formation.tfvars -var nb_nodes=3       # (à trouver) Plan: 1 to add
tofu state list                                            # (à trouver)
aws ec2 describe-tags --region us-east-1 --filters Name=key,Values=Name Name=resource-type,Values=instance --output table
aws ec2 describe-tags --region us-east-1 --filters Name=key,Values=centre_cout --output table
cat terraform.tfstate
```

1. Du bloc `default_tags` du provider : AWS l'applique à **toutes** les ressources créées (clé, volumes, VPC…), pas seulement aux machines.
2. Des métadonnées et un champ `encrypted_data` illisible : l'état contient les attributs de chaque ressource, parfois des secrets ; il est donc chiffré et jamais versionné.

### Exercice 3 : écrire le playbook Ansible

**Étape 1 : l'inventaire**

```bash
cd ~/padel365/ansible
tofu -chdir=../infra output ips
micro inventaire                       # [nodes], puis une IP par ligne
export ANSIBLE_PRIVATE_KEY_FILE=~/.ssh/padel365
ansible nodes -m ping                  # (à trouver)
```

**Étapes 2 et 3 : le playbook** : [solution/ansible/socle.yml](solution/ansible/socle.yml), variable `admin` = prénom du stagiaire.

```bash
cp ~/.ssh/padel365.pub cles/<prenom>.pub
ansible-playbook socle.yml --syntax-check     # (à trouver)
ansible-playbook socle.yml                    # (à trouver), deux fois
```

1. Première application : `changed=5` par machine ; seconde : `changed=0`.
2. Non : rien n'a changé dans `sshd_config`, donc la tâche ne l'a pas notifié.
3. Ansible réinstalle `fail2ban` sur cette machine (`changed=1`) et ne touche à rien d'autre.

**Étape 4 : prévoir avant d'agir**

```bash
ansible-playbook socle.yml --check --diff     # (à trouver) tree « changed », rien d'installé
ssh -i ~/.ssh/padel365 <prenom>@<IP>          # (à trouver), puis id : groupe sudo
```

### Exercice 4 : détruire

```bash
tofu destroy -var-file=formation.tfvars       # (à trouver), répondre yes
tofu state list                               # vide
```

1. Il ne détruit que les ressources de **son** état : `bootstrap`, le cluster et l'usine n'y sont pas.

## Testé

**Rejoué le 7 décembre 2026** (compte `testeur2`, clone réel de `pratique-6.1-depart`, fichiers de [solution/](solution/)) : `validate` OK ; `Plan: 9 to add` dont 6 `module.reseau` ; `nb_nodes=5` refusé avec le message de la validation ; `apply` : 9 ressources, 2 IP ; replan `No changes` ; `nb_nodes=3` : `Plan: 1 to add` ; `centre_cout = CC-1042` sur la clé, les volumes, le VPC, la passerelle ; état chiffré (`encrypted_data`). Ansible : `ping` SUCCESS sur 2 machines ; `changed=5` puis `changed=0` ; `fail2ban` supprimé à la main puis réinstallé (`changed=1`) ; `--check --diff` annonce `tree` sans l'installer ; `ssh` avec le compte créé : `groups=…,27(sudo)`. `Destroy complete! Resources: 9 destroyed.`, état vide, les deux machines `terminated`.

Rejeu précédent : 5 décembre 2026 (compte `adam`), mêmes résultats.

Points relevés lors de ce passage :

* L'énoncé faisait simuler `htop`, **déjà présent** dans l'image Ubuntu 24.04 : `--check` n'annonçait aucun changement. Remplacé par `tree`, absent de l'image.
* Après un redémarrage du Learner Lab, les machines ont de nouvelles IP : `tofu plan` affiche `Changes to Outputs`, et l'inventaire tiré de `tofu output` est périmé. Parade ajoutée dans les indices : `tofu apply -refresh-only`.
* Dans un nouveau terminal, `tofu output` échoue (`Failed to request input … passphrase_etat`) tant que les `export` ne sont pas refaits : l'état est chiffré.

## Points de vigilance

* Nouveau terminal : variables perdues, état illisible sans la passphrase.
* Indentation YAML : `handlers` au niveau de `tasks`.
* Compte AWS : vérifier qu'il ne reste aucune instance `padel365`.
