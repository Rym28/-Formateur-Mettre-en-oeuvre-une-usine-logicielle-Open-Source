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

Dossier [solution](solution/). `variables-ajout.tf` se colle à la fin de `variables.tf`.

## Commandes attendues

| Où | Commandes |
| :--- | :--- |
| Ex. 2, étape 2 | `tofu fmt` ; `tofu init` ; `tofu validate` ; `tofu plan -var-file=formation.tfvars -out=plan.tfplan` ; `tofu apply plan.tfplan` ; `tofu output` |
| Ex. 2, étape 3 | `tofu plan -var-file=formation.tfvars` ; le même avec `-var nb_nodes=3` ; `tofu state list` |
| Ex. 3, étape 1 | `tofu -chdir=../infra output ips`, puis `micro inventaire` : `[nodes]` et une IP par ligne ; `ansible nodes -m ping` |
| Ex. 3, étape 2 | `ansible-playbook socle.yml --syntax-check` ; `ansible-playbook socle.yml` |
| Ex. 3, étape 4 | `ansible-playbook socle.yml --check --diff` ; `ssh -i ~/.ssh/padel365 <prenom>@<IP>` |
| Ex. 4 | `tofu destroy -var-file=formation.tfvars` ; `tofu state list` |

## Réponses

**Ex. 1, étape 1** : entrées `nom`, `cidr`, `cidr_admin` ; sorties `vpc_id`, `subnet_id`, `security_group_id`. Sans défaut : `env`, `cle_ssh_publique`, `cidr_admin`, `passphrase_etat`. `encryption` chiffre l'état.

**Ex. 1, étape 6** : valeurs personnelles ou secrètes. L'ordre découle des références, nulle part écrit explicitement.

**Ex. 2, étape 2** : 9 ressources, dont 6 du module. L'IP est attribuée par AWS à la création. `nb_nodes=5` est refusé par la validation, avant tout appel à AWS.

**Ex. 2, étape 3** : `default_tags`. Le fichier contient `encrypted_data` et des métadonnées ; l'état peut contenir des secrets.

**Ex. 3, étape 3** : voir les valeurs observées ci-dessous ; à la seconde, 0. Le handler ne tourne pas, rien n'ayant changé. Ansible réinstalle `fail2ban` et laisse le reste.

**Ex. 4** : il ne détruit que ce que son état connaît.

## Testé

Solution jouée avec OpenTofu et deux Ubuntu 24.04 : `fmt`, `validate`, refus de `nb_nodes=5`, `ping` sur 2 machines, `changed=5` puis `changed=0`, réinstallation de `fail2ban` (`changed=1`), simulation de `tree`, connexion SSH du compte créé (groupe `sudo`). **Rejouée sur AWS Academy le 5 décembre 2026** (compte `adam`) : 9 ressources et 2 sources de données, puis `Destroy complete! Resources: 9 destroyed.` ; étiquette `centre_cout` vérifiée, `changed=5` puis `changed=0`, `--check --diff` annonce `tree` sans l'installer.

Points relevés lors de ce passage :

* L'énoncé faisait simuler `htop`, **déjà présent** dans l'image Ubuntu 24.04 : `--check` n'annonçait aucun changement. Remplacé par `tree`, absent de l'image.
* Après un redémarrage du Learner Lab, les machines ont de nouvelles IP : `tofu plan` affiche `Changes to Outputs`, et l'inventaire tiré de `tofu output` est périmé. Parade ajoutée dans les indices : `tofu apply -refresh-only`.
* Dans un nouveau terminal, `tofu output` échoue (`Failed to request input … passphrase_etat`) tant que les `export` ne sont pas refaits : l'état est chiffré.

## Points de vigilance

* Nouveau terminal : variables perdues, état illisible sans la passphrase.
* Indentation YAML : `handlers` au niveau de `tasks`.
* Compte AWS : vérifier qu'il ne reste aucune instance `padel365`.
