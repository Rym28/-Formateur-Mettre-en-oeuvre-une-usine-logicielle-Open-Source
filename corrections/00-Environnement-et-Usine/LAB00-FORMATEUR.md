# Atelier 00 (formateur) : relancer et arrêter l'usine

> Confidentiel. Mots de passe : [section dédiée](#mots-de-passe-à-communiquer-aux-stagiaires). Installation complète : [fiche 00](README.md).

## Adresses fixes

| Service | Adresse | Machine | IP fixe (Elastic IP) |
| :--- | :--- | :--- | :--- |
| GitLab | https://gitlab.44-221-116-169.sslip.io | `usine-gitlab` | `44.221.116.169` |
| Registre d'images | `registry.44-221-116-169.sslip.io` | `usine-gitlab` | `44.221.116.169` |
| Jenkins | https://jenkins.18-235-223-133.sslip.io | `usine-ci` | `18.235.223.133` |
| SonarQube | https://sonar.18-235-223-133.sslip.io | `usine-ci` | `18.235.223.133` |

Les IP sont réservées dans votre compte AWS : elles ne changent ni à l'arrêt, ni à la fin de session, ni le lendemain. Elles ne changent que si vous **détruisez** l'usine ou libérez les Elastic IP. Les stagiaires gardent donc le même `usine.env`.

## Étape 1 : Rouvrir la session

1. AWS Academy → **Start Lab**, attendre le voyant **vert**, puis cliquer sur **AWS**.
2. Ouvrir **CloudShell** en région `us-east-1` (N. Virginia), dans le compte **du formateur**.

**Avant** la fin des 4 h, un nouveau clic sur **Start Lab** prolonge la session sans coupure : faites-le à chaque pause.

## Étape 2 : Relancer l'usine

**À faire :** récupérez le script et démarrez l'usine.

**AWS CloudShell**

```bash
# Télécharge le script de pilotage de l'usine
curl -fsSL https://raw.githubusercontent.com/Rym28/devops-mettre-en-oeuvre-une-usine-logicielle-open-source/main/labs/00-Installation-Cluster-CloudShell/scripts/usine.sh -o usine.sh
# Démarre les deux machines et attend que les quatre services répondent
bash usine.sh demarrer
```

Comptez environ 5 minutes : GitLab démarre le dernier. Résultat attendu : `==> Usine prête.` Les dépôts, les images, les comptes et les mots de passe sont conservés ; les conteneurs redémarrent seuls. Si l'usine tourne déjà, la commande ne fait que le vérifier.

## Étape 3 : Vérifier ou arrêter

**À faire :** contrôlez l'usine à tout moment, et arrêtez-la le soir.

**AWS CloudShell**

```bash
# Affiche l'état des machines et des quatre services
bash usine.sh etat
# Arrête les deux machines (données et adresses conservées)
bash usine.sh arreter
```

Arrêtée, l'usine ne coûte plus que ses disques et ses deux IP fixes.

## Étape 4 : Prévenir les stagiaires

Leur environnement s'arrête aussi à la fin de **leur** session : ils suivent « Reprendre le travail » de leur Atelier 00. Démarrez l'usine **avant** eux.

## Mots de passe à communiquer aux stagiaires

Un identifiant par stagiaire, trois mots de passe. Les comptes sont déjà créés : ces commandes ne font que les **lire**.

**À faire :** affichez les comptes, à partir de la racine du dépôt.

**Terminal Git Bash, sur le poste du formateur**

```bash
# Copies rapatriées hors du dépôt : une ligne « identifiant;mot de passe » par stagiaire
cat ../comptes-gitlab.csv
cat ../comptes-jenkins.csv
cat ../comptes-sonarqube.csv
```

| Service | Copie locale (`C:\Traning\ib-cegos\`) | Source, si la copie est perdue |
| :--- | :--- | :--- |
| GitLab | `comptes-gitlab.csv` | **Aucune** : le fichier n'est plus sur `usine-gitlab`. Réinitialiser (ci-dessous) |
| Jenkins | `comptes-jenkins.csv` | État Terraform |
| SonarQube | `comptes-sonarqube.csv` | `/opt/usine/comptes-sonarqube.csv`, sur `usine-ci` |

```bash
# SonarQube : relit les comptes sur usine-ci
ssh -i labsuser.pem ubuntu@18.235.223.133 'sudo cat /opt/usine/comptes-sonarqube.csv'
# Jenkins : relit les comptes dans l'état Terraform
cd corrections/00-Environnement-et-Usine/usine
terraform output -json comptes_jenkins
```

Dans le fichier SonarQube, `jeton-analyse` n'est pas un compte : c'est le **jeton d'analyse de l'Atelier 07**, à remettre séparément.

### Vos comptes d'administration (à ne jamais communiquer)

Dans le même dossier `usine` :

```bash
# GitLab, identifiant root
terraform output -raw mot_de_passe_root_gitlab; echo
# Jenkins, identifiant admin
terraform output -raw mot_de_passe_admin_jenkins; echo
# SonarQube, identifiant admin
terraform output -raw mot_de_passe_admin_sonarqube; echo
```

### Remettre les accès

En message privé, un par stagiaire : identifiant, trois mots de passe, nom du binôme. Jamais à l'écran, dans un canal commun ou dans le dépôt public.

### Réutiliser un compte stagiaire (après un test ou une session)

Pour vos propres tests, utilisez le compte **`testeur`** (GitLab, Jenkins, SonarQube ; mots de passe dans les trois fichiers `comptes-*.csv`), pas un compte destiné à un stagiaire. Après chaque test : `bash reinitialiser-stagiaire.sh testeur --appliquer --branches`.

Le script efface ce que le stagiaire a laissé sur l'usine partagée : MR, commentaires, branches, tags d'image et signatures, `envs/<prenom>` du dépôt gitops, jetons, activité, jobs Jenkins, projet SonarQube. Le compte, son mot de passe initial et son rôle sont conservés. Sans `--appliquer`, il ne fait qu'afficher ce qu'il supprimerait. Jenkins et SonarQube doivent tourner.

```bash
cd corrections/00-Environnement-et-Usine/usine
# Essai : liste ce qui serait supprimé
bash reinitialiser-stagiaire.sh lea
# Suppression ; --branches remet aussi main et pratique-* de padel365 à l'état de reference-branches.txt (touche tous les stagiaires)
bash reinitialiser-stagiaire.sh lea --appliquer --branches
```

Sur une usine neuve et propre, enregistrez d'abord l'état de référence : `bash reinitialiser-stagiaire.sh --figer`.

### Mot de passe perdu ou changé

Les fichiers ne contiennent que les mots de passe **initiaux**.

| Service | Réinitialiser |
| :--- | :--- |
| GitLab | Connecté en `root` : *Admin* → *Users* → le stagiaire → *Edit* → *Password* |
| SonarQube | Connecté en `admin` : *Administration* → *Security* → *Users* → menu du stagiaire → *Change password* |
| Jenkins | Redonner celui de l'état Terraform : changé dans l'interface, il est rétabli au redémarrage par la configuration (JCasC) |

## Dépannage

| Symptôme | Cause et remède |
| :--- | :--- |
| `AWS refuse les identifiants` | Session expirée : **Start Lab**, puis rouvrir CloudShell. |
| `Adresses fixes introuvables` | Mauvais compte AWS, ou usine détruite. |
| `000` sur GitLab et le registre après le délai | GitLab démarre encore : relancer `bash usine.sh etat`. Sinon, console EC2 → `usine-gitlab` → *Reboot instance*. |
| `502` sur Jenkins ou SonarQube | Le conteneur démarre encore : patienter, puis *Reboot instance* sur `usine-ci`. |
| `000` sur Jenkins et SonarQube | Voir que `usine-ci` est `running`, puis *Reboot instance*. |
| SSH refusé | Votre adresse IP a changé : modifier la règle du port 22 du groupe `usine-mg7080` (console EC2), ou refaire l'`apply` avec le nouveau `cidr_admin`. |

## Fin de formation : tout supprimer

**Irréversible** : dépôts, images et comptes sont perdus, et les IP fixes libérées. À lancer là où l'état `terraform.tfstate` se trouve (dossier `usine`), avec le même outil que l'installation (`terraform` ou `tofu`) :

```bash
# Supprime les machines, les IP fixes et le groupe de sécurité
# cidr_admin : votre adresse IP publique suivie de /32, retrouvée automatiquement
terraform destroy -var cidr_admin="$(curl -s https://checkip.amazonaws.com)/32" -var 'stagiaires=["anouar","sharanjan","christophe","testeur"]'
```

`cidr_admin` n'a pas de valeur par défaut : il faut la fournir même pour détruire, mais sa valeur exacte n'a pas d'importance ici (par exemple `203.0.113.10/32` si vous l'écrivez à la main).

Si la supervision a été installée, elle a son propre état dans le dossier `usine-supervision` : la détruire aussi, **sans** `stagiaires` (variable inconnue de ce dossier) :

```bash
# Supprime la machine de supervision
cd ../usine-supervision
terraform destroy -var cidr_admin="$(curl -s https://checkip.amazonaws.com)/32"
```

## Testé

Le 2 décembre 2026, sur AWS Academy : arrêt puis démarrage des deux machines par ce script (4 min 30), mêmes IP, quatre services de retour en HTTPS. **Non testé** : une vraie expiration des 4 h, et l'exécution depuis CloudShell (script joué sous Git Bash).
