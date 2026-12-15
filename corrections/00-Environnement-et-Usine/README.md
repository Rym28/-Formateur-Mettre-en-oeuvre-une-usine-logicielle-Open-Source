# Fiche formateur — Atelier 00 : environnement et usine

> Confidentiel. À préparer **avant** la session, dans le Learner Lab du formateur.

**Usine déjà installée ? Pour la relancer ou l'arrêter : [LAB00-FORMATEUR.md](LAB00-FORMATEUR.md).**

## Ce que crée `usine/`

Deux instances `t3.large` (maximum du Learner Lab) : `usine-gitlab` (GitLab CE et registre) et `usine-ci` (Jenkins, SonarQube, Caddy), avec adresses fixes, noms `sslip.io` et certificats publics Let's Encrypt.

## Mise en place (une seule fois)

> **L'usine du 15 décembre 2026 (compte AWS 214455006978) existe déjà : ne relancez ni `plan` ni `apply`.** Pour la relancer, voir [LAB00-FORMATEUR.md](LAB00-FORMATEUR.md). Son état (`terraform.tfstate`) est sur le poste du formateur ; sans lui, par exemple depuis `bootstrap`, `apply` créerait une **deuxième** usine. Les commandes ci-dessous ne servent qu'après une destruction, sur le poste du formateur.

```bash
cd corrections/00-Environnement-et-Usine/usine
# Télécharge les providers
tofu init
# Affiche ce qui sera créé
tofu plan -var cidr_admin="$(curl -s https://checkip.amazonaws.com)/32" -var 'stagiaires=["anouar","sharanjan","christophe","testeur"]'
# Crée l'usine
tofu apply -var cidr_admin="$(curl -s https://checkip.amazonaws.com)/32" -var 'stagiaires=["anouar","sharanjan","christophe","testeur"]'
# Adresses à donner aux stagiaires
tofu output urls
```

1. **Dépôts** : `python construire-depots.py` construit `padel365.bundle` (`main` et les sept branches `pratique-*-depart`) et `gitops.bundle`.
2. **GitLab** : copier `preparer-gitlab.sh`, `stagiaires.txt` et les deux bundles sur `usine-gitlab` (`scp`), puis lancer `bash preparer-gitlab.sh stagiaires.txt`. Il crée les projets `padel365/padel365` et `padel365/gitops`, les comptes, pousse les dépôts, **puis** protège les branches. Relançable pour ajouter des stagiaires.
3. Récupérer `comptes-gitlab.csv` hors du dépôt, distribuer, puis supprimer les deux copies.
4. **Jetons** : sur `usine-gitlab`, `bash preparer-jetons.sh <hôte Jenkins>` crée les jetons de Jenkins et le webhook ; sa sortie (secrète) devient `/opt/usine/jenkins.env` sur `usine-ci`, sans l'afficher :
   `ssh … ubuntu@<IP usine-gitlab> 'bash preparer-jetons.sh <hôte Jenkins>' | ssh … ubuntu@<IP usine-ci> 'sudo sh -c "umask 077; cat > /opt/usine/jenkins.env"'`
5. **Jenkins et SonarQube** : copier `configurer-ci.sh` sur `usine-ci` et le lancer en root, avec `SONAR_ADMIN_PASSWORD` et `STAGIAIRES="anouar sharanjan christophe testeur"` : clé Cosign, jeton et comptes SonarQube, webhook Quality Gate, credentials et job `padel365`. Comptes dans `/opt/usine/comptes-sonarqube.csv`.
6. **Images** : copier `publier-images.sh` et `src.tar` (`git archive main -o src.tar` dans Padel365) sur `usine-ci`, puis `sudo bash publier-images.sh 1.4.0 1.4.1`.

Distribuer ensuite à chaque stagiaire son identifiant, ses trois mots de passe et le nom de son binôme. Les adresses, il les télécharge lui-même (`usine.env`).

## Publier les adresses pour les stagiaires

Les stagiaires téléchargent les adresses depuis GitHub (`usine.env`, Atelier 00, exercice 4). À refaire seulement si les Elastic IP changent (usine détruite puis recréée) : un simple arrêt les conserve. Le dépôt est public, donc les adresses aussi.

```bash
# Depuis corrections/00-Environnement-et-Usine/usine, sous Bash (pas PowerShell, qui ajouterait un BOM)
tofu output -raw usine_env > ../../../labs/00-Installation-Cluster-CloudShell/usine.env
# Enregistre et publie le fichier
git add ../../../labs/00-Installation-Cluster-CloudShell/usine.env
git commit -m "chore(lab00): publier les adresses de l'usine"
git push
```

## Où trouver les adresses et les mots de passe

À lancer dans `corrections/00-Environnement-et-Usine/usine`, **là où le `tofu apply` a été fait** (l'état `terraform.tfstate` s'y trouve).

| Ce que vous cherchez | Où le trouver |
| :--- | :--- |
| Les quatre adresses | `tofu output urls` |
| Les mêmes adresses, si l'état est perdu | Console AWS → EC2 → *Elastic IPs* → `usine-gitlab` et `usine-ci`. L'IP `3.91.10.20` donne `gitlab.3-91-10-20.sslip.io` ; `gitlab` et `registry` sont sur `usine-gitlab`, `jenkins` et `sonar` sur `usine-ci` |
| Le compte `root` de GitLab | `tofu output -raw mot_de_passe_root_gitlab` |
| Le compte `admin` de Jenkins | `tofu output -raw mot_de_passe_admin_jenkins` |
| Les comptes Jenkins des stagiaires | `tofu output -json comptes_jenkins` |
| Les comptes GitLab des stagiaires | `comptes-gitlab.csv`, dans le dossier parent du dépôt ([détail](LAB00-FORMATEUR.md#mots-de-passe-à-communiquer-aux-stagiaires)) |
| Le compte `admin` de SonarQube | `tofu output -raw mot_de_passe_admin_sonarqube` (changé au premier démarrage, avant l'ouverture sur Internet) |
| Les comptes SonarQube des stagiaires et le jeton d'analyse | `/opt/usine/comptes-sonarqube.csv`, sur `usine-ci` |
| La connexion SSH aux deux machines | `tofu output ssh` (clé `labsuser.pem` du Learner Lab, *AWS Details*) |

```bash
# Affiche les adresses
tofu output urls
# Affiche l'identifiant et le mot de passe Jenkins de chaque stagiaire
tofu output -json comptes_jenkins
# Affiche l'identifiant et le mot de passe GitLab de chaque stagiaire (depuis le dossier `usine`)
cat ../../../../comptes-gitlab.csv
```

Utiliser la **même liste d'identifiants** dans `stagiaires.txt`, dans la variable `stagiaires` et dans SonarQube : un seul identifiant, trois mots de passe.

L'état OpenTofu contient les mots de passe générés (GitLab `root`, Jenkins) en clair : ne jamais le versionner ni le partager.

## Décisions à valider

* Usine partagée plutôt qu'une par stagiaire (revue en binôme, taille maximale des instances).
* L'ancien dépôt Kubernetes est **déplacé** dans `~/cluster-k8s`, pas supprimé : il contient l'état Terraform du cluster, sans lequel `cluster-destroy` ne peut plus rien supprimer.
* Le script `outils-devops.sh` est téléchargé depuis GitHub (branche `main`) : il doit y être poussé, à jour, avant la session.

## Risques connus

* Jenkins : tout utilisateur connecté a tous les droits et les builds accèdent au Docker de la machine. Acceptable pour une usine jetable de formation, jamais ailleurs.
* La session du Learner Lab dure 4 h : relancer **Start Lab** pendant la pause, sinon l'usine s'arrête pour toute la salle.
* Le dépôt GitHub de la formation est le dépôt cloné par les stagiaires : si `corrections/` y est poussé, ils lisent les corrigés.

## État des tests

Déployée le 2 décembre 2026 sur AWS Academy (avec Terraform) : quatre services en HTTPS, comptes Jenkins `lea` et `hugo`, mot de passe SonarQube changé. Comptes GitLab `lea` et `hugo`, dépôts et protection vérifiés avec `lea` (clone, push d'une branche, refus sur `pratique-2.1-depart`, dépôt GitOps, droits du registre). Troisième stagiaire `adam` ajouté le même jour sur les trois services, connexions des trois comptes vérifiées par API. Images 1.4.0 et 1.4.1 publiées ; pipeline de l'Atelier 04 joué en entier par `lea` (push, webhook, 13 tests, image publiée). **Restent à jouer** : le `Jenkinsfile` complet de `main` (Quality Gate, Cosign, GitOps) et l'écran SonarQube côté stagiaire.

Recréée le 9 décembre 2026 dans le Learner Lab 058264487730 (session Anouar, Sharanjan, Christophe), avec Terraform : quatre services en HTTPS, comptes `anouar`, `sharanjan`, `christophe` et `testeur` vérifiés sur GitLab (clone des 8 branches), Jenkins et SonarQube ; dépôts poussés et protégés, jetons et webhook Jenkins, images 1.4.0 et 1.4.1 publiées, état de référence figé. L'ancienne usine (compte 905418408136) n'est plus pilotée : son état est dans `usine/ancien-compte-905418408136/`.

Recréée le 15 décembre 2026 dans le Learner Lab 214455006978 (session MG918 : clement, francois, daniel, lamyae, abdelhadi, laura, testeur), avec Terraform depuis le poste du formateur : GitLab `44.221.116.169`, CI `18.235.223.133`. Mêmes étapes que ci-dessus, plus les branches MG918 de l'Atelier 02 (`pratique-iac-depart`, `pratique-ansible-depart`) et le runner GitLab (`usine.sh runner` de MG918). Écarts : premier démarrage de Jenkins en échec (plugins), relancé à la main puis mot de passe admin SonarQube changé ; mots de passe GitLab, Jenkins et SonarQube des stagiaires remis aux valeurs déjà distribuées (les `comptes_jenkins` de l'état Terraform ne sont donc plus ceux en service) ; job `padel365` en `numToKeep(0)`. Détail : `FICHE-FORMATEUR-MG918.md` du dépôt MG918. L'usine précédente (compte 058264487730) : état dans `usine/ancien-compte-058264487730/`.
