# Corrigé formateur — Atelier 05 : OpenTofu et Ansible

> Confidentiel. Chapitre 6, objectif 5. Durée : **55 min** (le stagiaire complète des squelettes).

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 5 min | Étape 0 et lecture |
| 15 min | Exercice 1 : compléter le code OpenTofu |
| 15 min | Exercice 2 (dont 3 machines, puis retour à 2) |
| 15 min | Exercice 3 : compléter le playbook |
| 3 min | Exercice 4 |

Retard ? Faire sauter l'étape 4 de l'exercice 2 (3 machines) et `--check --diff` (exercice 3, étape 3). Aider en renvoyant à l'indice suivant, pas à la solution.

## Préparation

Branche `pratique-6.1-depart` : à partir de `main`, remplacer `infra/main.tf`, `infra/variables.tf`, `infra/outputs.tf` et `ansible/socle.yml` par ceux du dossier [depart](depart/), et supprimer `infra/*.tfvars`.

## Solutions

Dossier [solution](solution/) : un projet **complet et autonome** (fichiers fournis par la branche de départ, plus ceux complétés par le stagiaire). Il se vérifie tel quel : `cd solution/infra && tofu init -backend=false && tofu validate`. Les fichiers `main.tf`, `variables.tf`, `outputs.tf`, `formation.tfvars` et `socle.yml` sont identiques à ceux de l'annexe de l'énoncé (sauf `admin: lea` au lieu de `<prenom>`) ; les deux variables ajoutées par le stagiaire sont à la fin de `variables.tf`.

## Corrigé, exercice par exercice

Pour chaque étape : les commandes, puis les réponses. Toutes les commandes sont données dans l'énoncé ; le stagiaire complète les `???` du code. Fichiers complets : [solution/](solution/) (aussi en annexe de l'énoncé).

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
    | `env` | elle change d'un environnement à l'autre (dev, recette, prod) | `formation.tfvars` (exercice 1, étape 3) |
    | `cle_ssh_publique` | propre à chaque stagiaire | `export TF_VAR_cle_ssh_publique=…` (exercice 2, étape 1) |
    | `cidr_admin` | propre à chaque stagiaire (l'IP de son bootstrap) | `export TF_VAR_cidr_admin=…` |
    | `passphrase_etat` | secrète : jamais dans un fichier | `read -s` puis `export TF_VAR_passphrase_etat` |

    À faire dire au stagiaire : « pas de défaut » ne veut pas dire « facultative », au contraire, c'est une valeur **obligatoire**.

**Étapes 2 à 4 : compléter le code** : [solution/infra/main.tf](solution/infra/main.tf), [variables.tf](solution/infra/variables.tf) (les deux dernières variables), [outputs.tf](solution/infra/outputs.tf), [formation.tfvars](solution/infra/formation.tfvars).

| Étape | Le stagiaire complète | Réponses |
| :--- | :--- | :--- |
| 2 : provider | 2 `???` | `padel365`, `CC-1042` |
| 3 : blocs fournis | rien : il recopie le module, l'image, la clé, la sortie `ips` et `formation.tfvars` | — |
| 4 : variables | 3 `???` dans `variables.tf` | `number`, `string`, `t3.small` |
| 4 : machines | 4 `???` dans `main.tf` | `var.nb_nodes`, `data.aws_ami.ubuntu.id`, `var.instance_type`, `aws_key_pair.formation.key_name` |

1. `cidr_admin` (l'IP de bootstrap) est personnelle et `passphrase_etat` est secrète : ni l'une ni l'autre ne va dans un fichier versionné ; elles passent par `TF_VAR_…`.

### Exercice 2 : planifier et appliquer

**Étape 1 : valeurs personnelles** : commandes données (`ssh-keygen`, `cat`, `curl`, trois `export TF_VAR_…`, `read -s`), puis `backend_override.tf`.

**Étape 2 : de l'initialisation à l'application**

```bash
tofu fmt
tofu init
tofu validate
tofu plan -var-file=formation.tfvars -out=plan.tfplan
tofu apply plan.tfplan
tofu output
tofu plan -var-file=formation.tfvars -var nb_nodes=5       # question 2
```

1. `Plan: 9 to add` : 6 lignes `# module.reseau…` (VPC, sous-réseau, passerelle Internet, table de routage, association, groupe de sécurité), plus la clé et les 2 machines.
2. Refus : `Error: Invalid value for variable … nb_nodes doit être compris entre 1 et 3.` Le `plan` a déjà lu AWS (image Ubuntu, zones : il affiche même `Plan: 7 to add`), mais il s'arrête sur l'erreur : aucun plan utilisable, rien n'est créé. C'est le rôle de la contrainte : refuser une valeur absurde avant toute création.

**Étape 3 : relancer, puis voir dans AWS**

```bash
tofu plan -var-file=formation.tfvars                       # No changes : idempotence
aws ec2 describe-tags --region us-east-1 --filters Name=key,Values=Name Name=resource-type,Values=instance --output table
```

Puis console AWS : EC2 → Instances, filtre `padel365`, onglet **Balises**.

1. Du bloc `default_tags` du provider (exercice 1, étape 2) : AWS l'applique à **toutes** les ressources créées (clé, volumes, VPC…), pas seulement aux machines.

**Étape 4 : passer à 3 machines, puis revenir à 2**

```bash
micro formation.tfvars                                     # nb_nodes = 3
tofu plan -var-file=formation.tfvars -out=plan.tfplan      # Plan: 1 to add, 0 to change, 0 to destroy
tofu apply plan.tfplan
micro formation.tfvars                                     # nb_nodes = 2
tofu plan -var-file=formation.tfvars -out=plan.tfplan      # Plan: 0 to add, 0 to change, 1 to destroy
tofu apply plan.tfplan
```

1. `1 to add, 0 to change, 0 to destroy` : seule `aws_instance.node[2]` (`padel365-dev-3`) est ajoutée. La sortie `ips` change aussi (`Changes to Outputs`).
2. Non : `node[0]` et `node[1]` sont déjà dans l'état et conformes, OpenTofu n'y touche pas. Au retour à 2, il détruit `node[2]`, la dernière.

À faire dire : on ne crée ni ne supprime une machine à la main, on change le code ; le plan montre l'écart avant d'agir.

### Exercice 3 : écrire le playbook Ansible

**Étape 1 : l'inventaire**

```bash
cd ~/padel365/ansible
tofu -chdir=../infra output ips
micro inventaire                       # [nodes], puis une IP par ligne
export ANSIBLE_PRIVATE_KEY_FILE=~/.ssh/padel365
ansible nodes -m ping
```

**Étape 2 : le playbook** : [solution/ansible/socle.yml](solution/ansible/socle.yml). Les 4 `???` du squelette : `nodes`, le prénom du stagiaire, `present`, `sudo`.

```bash
cp ~/.ssh/padel365.pub cles/<prenom>.pub
ansible-playbook socle.yml --syntax-check
ansible-playbook socle.yml
```

**Étape 3 : relancer, puis prévoir avant d'agir**

```bash
ansible-playbook socle.yml                    # seconde fois : changed=0
ansible-playbook socle.yml --check --diff     # après ajout de tree : tree « changed », rien d'installé
ssh -i ~/.ssh/padel365 <prenom>@<IP>          # puis id : groupe sudo ; exit
```

1. Première application : `changed=3` par machine (paquets, compte, clé) ; seconde : `changed=0`. Chaque tâche décrit un état voulu : la machine y est déjà, Ansible n'a rien à corriger.

### Exercice 4 : détruire

```bash
tofu destroy -var-file=formation.tfvars       # répondre yes
tofu state list                               # vide
```

1. Il ne détruit que les ressources de **son** état : `bootstrap`, le cluster et l'usine n'y sont pas.

## Testé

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
