# Corrigé formateur — Atelier 01 : Workflow collaboratif avec Git

> Confidentiel : à diffuser uniquement en fin d'atelier. Chapitre 2 du programme MG7080, objectif 2. Durée : 1 h.

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 5 min | Exercice 1, étapes 1-2 : identité Git, jeton GitLab, clone |
| 10 min | Exercice 1, étapes 3-4 : exploration, branche de départ |
| 15 min | Exercice 2 : branche, modification, commit, push |
| 20 min | Exercice 3 : MR, revue croisée, correction, approbation |
| 10 min | Démonstration formateur : fusion d'une MR, conflit sur une seconde MR, débrief trunk-based |

## Ce que le stagiaire doit trouver

Le stagiaire écrit lui-même ; aider en renvoyant à l'indice suivant, jamais à la solution.

* Ex. 2, étape 3 : `git status`, `git diff`.
* Ex. 3, étape 3 : `git add <fichier>`, `git commit -m "docs(api): …"`, `git push`.

## Préparation (avant la session)

1. Créer sur GitLab le groupe `padel365` et le projet `padel365`, puis y pousser le contenu de `padel365/padel365/` (branche `main` = corrigé final).
2. Créer la branche `pratique-2.1-depart` à partir de `main`, avec les modifications ci-dessous, et la pousser.
3. Protéger `main` et `pratique-2.1-depart` (*Settings → Repository → Protected branches* : droit de *push* = *No one*, droit de *merge* = *Maintainers*). GitLab protège `main` d'office, mais avec *push* = *Maintainers* : modifiez cette règle, et ajoutez celle de `pratique-2.1-depart`, qui n'est **pas** protégée par défaut. Les stagiaires ne peuvent alors ni pousser directement ni fusionner : le bouton *Merge* disparaît de leurs MR, remplacé par « Ready to merge by members who can write to the target branch ».
   **Vérifier avec un compte Developer** que `git push origin HEAD:pratique-2.1-depart` est refusé (`remote: GitLab: You are not allowed to push code to protected branches on this project.`). Sans cette protection, un seul push sur la branche cible suffit à faire passer les MR concernées pour fusionnées : GitLab les ferme et supprime leur branche source (constaté lors des tests).
4. Ajouter chaque stagiaire au projet avec le rôle **Developer**, et fixer la revue circulaire à 3 : A relit B, B relit C, C relit A (chacun est auteur d'une MR et relecteur d'une autre). Pas de binômes.
5. Vérifier depuis un poste stagiaire que le clone HTTPS avec un jeton personnel fonctionne (certificat du serveur, proxy). Si le serveur a un certificat interne, préparer le fichier `.crt` à distribuer : sans lui, le clone échoue (`SSL peer certificate or SSH remote key was not OK` sous Windows, `SSL certificate problem: self-signed certificate` sous Linux). La commande à donner est limitée au serveur : `git config --global http.https://gitlab.local/.sslCAInfo <fichier>`. La forme sans adresse (`http.sslCAInfo`) remplace toutes les autorités de confiance de Git : vérifié, GitHub devient alors inaccessible.
6. Le dépôt contient un `.gitattributes` (`* text=auto eol=lf`) : sous Windows (`core.autocrlf=true` par défaut), il supprime l'avertissement « LF will be replaced by CRLF » que `git diff` et `git add` affichaient sinon. La branche de départ doit être créée **après** ce commit.

### Contenu de `pratique-2.1-depart`

Dans `api/src/main/java/fr/padel365/version/VersionController.java`, remplacer la méthode `version()` (annotation `@GetMapping` comprise) par :

```java
    // TODO pratique 2.1 : exposer GET /api/version, qui renvoie le champ version
```

Garder l'import de `GetMapping`, que le stagiaire utilisera. Supprimer `api/src/test/java/fr/padel365/version/VersionControllerTest.java` (il appelle `version()` et ne compilerait plus), puis committer : `chore: préparer la pratique 2.1`.

```bash
git switch -c pratique-2.1-depart main
# modifier VersionController.java, supprimer VersionControllerTest.java
git commit -am "chore: préparer la pratique 2.1"
git push -u origin pratique-2.1-depart
```

## Code attendu en fin d'atelier

La ligne de Javadoc est rédigée par chaque stagiaire : son texte varie. Exemple :

```java
    /** Version et commit en cours d'exécution : témoin de chaque déploiement. */
    @GetMapping("/api/version")
    public Version version() {
        return version;
    }
```

Deux commits sur la branche du stagiaire : `feat(api): ajouter GET /api/version`, puis `docs(api): documenter GET /api/version`.

## Réponses attendues

**Exercice 1, étape 3**
1. Une seule branche locale (`main`, celle par défaut du dépôt). Huit branches distantes : `origin/main` et sept `origin/pratique-*-depart`. `git branch -r` affiche aussi `origin/HEAD`, qui n'est pas une branche mais un pointeur vers la branche par défaut. Le nombre augmente dès que des stagiaires poussent leur branche.
2. `origin` est le nom donné par défaut au dépôt distant cloné. `origin/main` est une copie locale, en lecture seule, de l'état de `main` sur le serveur lors du dernier `fetch`, `pull` ou `clone`.
3. `git log -1 main` affiche l'auteur **Formateur Padel365** (ligne `Author:`) et le message **`feat: application Padel365 1.4.0`** (dépôt de l'usine relevé le 2 décembre 2026, commit `8c681074`). L'option `-1` limite l'affichage au dernier commit ; `main` désigne la branche. À relire si `main` a reçu de nouveaux commits.

**Exercice 1, étape 4**
1. Git a trouvé une branche distante `origin/pratique-2.1-depart` du même nom : il a créé la branche locale et l'a configurée pour **suivre** la branche distante (« branch set up to track »).
2. API : dossier **`api/`** (Java, Spring Boot ; on y voit `pom.xml` et `src/`). Frontend : dossier **`web/`** (React, servi par Nginx ; on y voit `package.json` et `src/`). La réponse se lit dans la section « Arborescence » du `README.md` ; le schéma en haut du fichier la confirme : `web (React + Nginx) → api (Spring Boot) → PostgreSQL`.

    ![Section « Arborescence » du README.md affichée avec less](img/atelier01-corr-arborescence.png)

**Exercice 2, étape 3**
1. `modified` dans la section *Changes not staged for commit* : le fichier est modifié, mais pas encore dans la zone de préparation.
2. `+` : ligne ajoutée ; `-` : ligne supprimée (ici, la ligne `TODO`).
3. Non. On ne commite que ce qui relève de la fonctionnalité, en ajoutant les fichiers un par un ou avec `git add -p`. Pour l'éviter durablement : ajouter le motif au `.gitignore` du projet, ou au fichier d'exclusion global de son poste (`core.excludesFile`) pour ce qui est propre à son éditeur.

**Exercice 2, étape 5**
1. `-u` (`--set-upstream`) associe la branche locale à la branche distante. Ensuite, `git push` et `git pull` sans argument suffisent.
2. C'est le lien direct pour créer une Merge Request depuis cette branche.

**Exercice 3, étape 3**
1. Deux commits. Non : la MR suit la **branche**, elle se met à jour à chaque push.
2. Grâce au suivi configuré par `-u` à l'exercice 2.

**Exercice 3, étape 4**
1. Des intégrations petites et fréquentes : moins de conflits, et des conflits plus petits ; un retour rapide ; pas d'« enfer de la fusion » en fin de fonctionnalité ; une branche principale toujours proche de ce qui part en production.
2. Une CI rapide et fiable sur chaque commit (tests automatisés), une revue légère et rapide, des feature flags pour livrer du code inachevé désactivé, et une branche principale toujours déployable.

## Points de vigilance

* **MR vers `main`** (erreur la plus fréquente) : l'onglet *Changes* montre alors des dizaines de fichiers. Corriger avec *Edit* → *Target branch*.
* **Création du jeton** (GitLab 18) : avatar → *Edit profile* → *Access* → *Personal access tokens* → *Generate token* → **Legacy token**. Le mot de passe du compte fonctionne aussi pour Git en HTTPS tant que la double authentification n'est pas activée (vérifié) : le jeton reste la pratique à enseigner.
* **Jeton refusé** : portée `write_repository` oubliée, ou ancien mot de passe mémorisé par le gestionnaire d'identifiants. Sous Windows : *Gestionnaire d'identifiants* → *Informations d'identification Windows* → supprimer l'entrée `git:https://gitlab.local`.
* **Fins de ligne** : le `.gitattributes` du dépôt impose LF partout. Si un `git diff` montre malgré tout le fichier entier modifié, le stagiaire a probablement enregistré en CRLF avec un éditeur qui ignore `.gitattributes` : `git add --renormalize .` corrige.
* **Démonstration du conflit** (scénario joué et vérifié) : fusionner une MR **complète** (ses 2 commits, Javadoc comprise). Les autres MR passent en conflit dans GitLab. En local, `git rebase origin/pratique-2.1-depart` écarte le premier commit, identique à celui déjà fusionné (`skipped previously applied commit`), puis s'arrête sur la ligne de Javadoc. Le conflit n'existe **que** parce que chacun a rédigé sa propre Javadoc : si tous copient la même phrase, le rebase passe sans conflit.
  * En gardant sa propre ligne : `git rebase --continue` **ouvre l'éditeur** (Vim par défaut sous Git for Windows : `Échap`, `:wq`), puis `git push --force-with-lease` ; la MR redevient fusionnable et propose de remplacer la Javadoc déjà fusionnée.
  * En gardant la ligne déjà fusionnée : le commit devient vide et Git l'écarte sans rien demander ; la MR ne contient plus rien et peut être fermée.
