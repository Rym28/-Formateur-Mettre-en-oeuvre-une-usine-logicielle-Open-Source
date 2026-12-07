# Corrigé formateur — Atelier 04 : Intégration continue avec Jenkins

> Confidentiel : à diffuser uniquement en fin d'atelier. Chapitre 5 du programme MG7080, objectif 4. Durée : 1 h.

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 5 min | Étape 0 : clone, branche `feature/ci-<prenom>` |
| 12 min | Exercice 1 : pipeline minimal, premier push, premier build déclenché par le webhook |
| 15 min | Exercice 2 : Build + Tests, rapport de tests, test cassé puis `git revert` |
| 20 min | Exercice 3 : `environment`, étape Image (écrite par le stagiaire), Publier, `docker pull` depuis `bootstrap` |
| 8 min | Exercice 4 : comparaison Jenkins / GitHub Actions / GitLab CI, débrief |

Le premier build de chaque stagiaire télécharge les dépendances Maven (environ 1 à 2 min) ; les suivants profitent du cache `~/.m2` de l'agent. Lancer le premier push de l'exercice 1 dès que possible.

## Ce que le stagiaire doit trouver

Le stagiaire écrit lui-même ; aider en renvoyant à l'indice suivant, jamais à la solution.

* **À écrire par le stagiaire** (instructions DevOps simples) : les commandes Maven des étapes `Build` et `Tests` et le chemin des rapports `junit` (squelette fourni), `docker build -t $IMAGE_API api/` (étape `Image`), `docker push $IMAGE_API` (étape `Publier`), et le commit et push de la régression (vus à l'Atelier 01). `git revert` est **donné** dans l'énoncé : l'Atelier 01 ne le fait pas pratiquer.
* **Fourni prêt** (Groovy) : le bloc `environment` (nom et tag de l'image), le bloc `withCredentials` avec la connexion au registre, le bloc final `post` (archivage du JAR, déconnexion). La régression se fait dans `micro` (une lettre à changer), sans commande `sed`.
* Solution : [solution/Jenkinsfile](solution/Jenkinsfile), identique à l'annexe de l'énoncé (prénom `lea`). **Jouée dans le Jenkins de l'usine le 7 décembre 2026** (branche `feature/ci-testeur`, build #2 `SUCCESS` : 13 tests, `Login Succeeded` avec mot de passe masqué `****`, image `ci-testeur-29ea1604` publiée, JAR archivé).

## Préparation de l'usine (avant la session)

Jenkins tourne sur l'instance `usine-ci` (voir la fiche de l'Atelier 00). À préparer :

1. **Agent `docker`** : un agent (ou le nœud intégré) portant l'étiquette `docker`, avec Java 21, Maven 3.9, le client Docker et l'accès au démon Docker (Trivy, Cosign et yq servent aux Ateliers 06 et 07). Le pipeline de l'atelier n'utilise que Java, Maven et Docker.
2. **Plugins** : Pipeline (`workflow-aggregator`), Git, Pipeline: Multibranch, JUnit, Credentials Binding, **Multibranch Scan Webhook Trigger** ; pour les Ateliers 06 et 07 : SonarQube Scanner (`sonar`).
3. **Variable globale** `PADEL365_REGISTRY_HOST` = adresse du registre GitLab (sans `https://`), et `PADEL365_GITLAB_HOST` = adresse de GitLab : *Administrer Jenkins* → *System* → *Global properties* → *Environment variables*. Le `Jenkinsfile` de l'atelier et celui de `main` les lisent ; sans elles, il vise `registry.local` et `gitlab.local`.
4. **Credential `registry`** (type *Username with password*) : un compte GitLab (ou un jeton de déploiement du projet) avec les droits `read_registry` et `write_registry` sur `padel365/padel365`.
5. **Credential de lecture du dépôt** (type *Username with password*, jeton `read_repository`) pour le job.
6. **Job `padel365`** de type *Multibranch Pipeline* :
   * source *Git*, dépôt `https://<gitlab>/padel365/padel365.git`, credential de lecture ;
   * comportements : découverte des branches, puis filtre par nom avec caractères génériques, **inclure `feature/ci-*`** : seules les branches des stagiaires sont construites (ni `main`, ni les branches `pratique-*`, dont le pipeline complet exige SonarQube) ;
   * *Scan Multibranch Pipeline Triggers* : déclenchement par webhook (plugin Multibranch Scan Webhook Trigger), jeton `padel365`.
7. **Webhook GitLab** : projet `padel365/padel365` → *Settings* → *Webhooks*, URL `https://<jenkins>/multibranch-webhook-trigger/invoke?token=padel365`, événement *Push events*. À chaque push, GitLab appelle Jenkins, qui scanne les branches et lance le build de celles qui ont changé.
8. **Comptes Jenkins** : un compte par stagiaire (ou l'authentification GitLab), avec au minimum la lecture des jobs et la consultation des builds.
9. **Registre GitLab** : activé sur le projet `padel365/padel365`. Les images se rangent obligatoirement **sous un projet** (`<registre>/padel365/padel365/api`) : le registre GitLab refuse une image directement sous le groupe (`<registre>/padel365/api`).

Vérifier avant la session, avec une branche `feature/ci-test` contenant [solution/Jenkinsfile](solution/Jenkinsfile) : un push déclenche le build, les 5 étapes passent, l'image apparaît dans le registre.

## Corrigé, exercice par exercice

Pour chaque étape : les commandes, puis les réponses aux questions. Les lignes marquées **(à trouver)** ne sont pas dans l'énoncé : le stagiaire les construit avec les indices.

### Étape 0 : préparer votre branche

```bash
ssh bootstrap
git clone "$GITLAB_URL/padel365/padel365.git" ~/padel365-ci
cd ~/padel365-ci
git switch pratique-5.1-depart
git switch -c feature/ci-<prenom>
ls
```

Pas de `Jenkinsfile` dans la liste.

### Exercice 1 : un premier pipeline

**Étape 1 : écrire le pipeline minimal**

```bash
micro Jenkinsfile        # recopier le pipeline de l'énoncé, <prenom> remplacé
```

**Étape 2 : pousser et observer**

```bash
git add Jenkinsfile
git commit -m "ci: pipeline minimal"
git push -u origin feature/ci-<prenom>
```

Dans Jenkins : job `padel365` → branche `feature/ci-<prenom>` → build `#1` → **Console Output** : message de l'étape `Outils`, versions de Java, Maven et Docker, `Finished: SUCCESS`.

1. Le push : GitLab a appelé le webhook de Jenkins, qui a scanné les branches, découvert `feature/ci-<prenom>` (nouvelle ou modifiée) et lancé son build.
2. `feature/ci-<prenom>` : la variable `BRANCH_NAME` est fournie par le job *Multibranch Pipeline*, qui crée un sous-job par branche.
3. Dans le dépôt, à la racine de la branche : le pipeline est versionné, relu en Merge Request et propre à chaque branche, comme le code (Pipeline as Code).

### Exercice 2 : compiler et tester à chaque push

**Étape 1 : ajouter les étapes Build et Tests**

Les trois `???` du squelette :

```groovy
        dir('api') { sh 'mvn -B package -DskipTests' }     // Build
        dir('api') { sh 'mvn -B verify' }                  // Tests
        always { junit 'api/target/surefire-reports/*.xml' }
```

```bash
git commit -am "ci: build et tests"
git push
```

Page du build → **Tests** : 13 tests, aucun échec.

1. 13 tests : 10 dans `ScoreTest` (dont les cas paramétrés), 1 dans `ClassementServiceTest`, 2 dans `VersionControllerTest`.
2. Les tests sont lancés à l'étape suivante (`mvn verify`) : une étape = une responsabilité, et le journal montre clairement si c'est la compilation ou les tests qui échouent.

**Étape 2 : casser un test, puis le réparer**

```bash
micro api/src/test/java/fr/padel365/match/ScoreTest.java   # Ctrl+F 6-4 6-3 : Equipe.A devient Equipe.B
git diff
git commit -am "test: régression volontaire"               # (à trouver)
git push                                                   # (à trouver)
# build rouge : Tests → victoire_en_deux_sets en échec
git revert --no-edit HEAD                                  # donnée dans l'énoncé (première rencontre)
git log --oneline -3
git push
```

1. Jenkins, quelques minutes après le push (durée du build), avant toute Merge Request et tout déploiement : c'est la boucle de retour rapide de l'intégration continue.
2. Non : on voit le commit fautif puis le commit « Revert … » qui l'annule. `git revert` ajoute un commit inverse sans réécrire l'historique : les collègues qui ont déjà récupéré la branche n'ont aucun conflit, et l'équipe garde la trace de l'erreur. (À l'oral, si la question vient : `git reset` suivi d'un push forcé réécrirait la branche distante.)

### Exercice 3 : construire et publier l'image

**Étape 1 : nommer l'image** : bloc `environment` fourni, recopié après `agent` avec le prénom du stagiaire. Erreur fréquente : bloc collé dans `stages` au lieu d'être au même niveau que `agent`.

**Étape 2 : construire l'image**

```groovy
        sh 'docker build -t $IMAGE_API api/'      // (à trouver)
```

**Étape 3 : publier l'image**

```groovy
          sh 'docker push $IMAGE_API'             // (à trouver), dans le bloc withCredentials fourni
```

Le bloc final `post` est fourni. Puis :

```bash
git commit -am "ci: image et publication"
git push
```

Journal attendu : `Login Succeeded` (la ligne `echo ****` montre le mot de passe masqué), puis `ci-<prenom>-<8 caractères>: digest: sha256:…`, `Archiving artifacts`, `Finished: SUCCESS`. Fichier complet : [solution/Jenkinsfile](solution/Jenkinsfile).

**Étape 4 : vérifier l'image publiée**

```bash
docker login $REGISTRE
docker pull $REGISTRE/padel365/padel365/api:ci-<prenom>-<8 premiers caractères du commit>
git log -1
```

1. Les 8 caractères à la fin du tag (`ci-<prenom>-29ea1604`) sont les 8 premiers de l'identifiant du commit (`commit 29ea1604…`). L'image est donc reliée à un commit précis : en cas de problème, `git show 29ea1604` (ou la page du commit dans GitLab) montre le code exact qui l'a produite.
2. Non : on ne voit que le nom `registry` (`credentialsId: 'registry'`). Le vrai mot de passe (le jeton du compte `jenkins-registre`) est rangé, chiffré, dans les credentials Jenkins ; `withCredentials` le prête le temps de l'étape et Jenkins le remplace par `****` dans le journal.
3. `padel365-api.jar`, le JAR de l'API : le fichier exact produit par ce build, téléchargeable depuis Jenkins (pour un test, une analyse ou un déploiement hors conteneur), sans avoir à le reconstruire.

### Exercice 4 : Jenkins, GitHub Actions, GitLab CI

Lecture et comparaison, sans commande. Repérage attendu : Jenkins se déclenche par le webhook et s'exécute sur l'agent `docker` ; GitHub Actions sur `on: push`, sur une machine `ubuntu-latest` ; GitLab CI à chaque push par défaut, dans le conteneur `maven:3.9-eclipse-temurin-21`. La commande est partout `mvn -B verify` dans `api`.

1. Non : `when { branch 'main' }` n'exécute l'étape que sur `main`. Équivalent GitHub Actions : `if: github.ref == 'refs/heads/main'` sur le job ou l'étape, ou un filtre `on: push: branches: [main]`.
2. Pour GitLab CI : rien à installer ni à maintenir à côté de GitLab, résultats des tests affichés directement dans la Merge Request, un seul outil pour le code et le pipeline. Pour garder Jenkins : il est déjà en place et l'équipe le connaît, les pipelines existants n'ont pas à être réécrits, il est très extensible (plugins) et ne dépend pas de la forge Git.

Le `Jenkinsfile` de `main` est le pipeline complet (Qualité, Quality Gate, Scan, SBOM et signature, Déployer) : il sert aux Ateliers 06 et 07. Ses étapes `Publier` et suivantes ne s'exécutent que sur `main`.

## Points de vigilance

* **Le webhook ne déclenche rien** : vérifier dans GitLab (*Settings* → *Webhooks* → *Recent events*) le code de réponse de Jenkins, puis l'URL et le jeton. En secours, le stagiaire peut lancer un scan depuis la page du job.
* **`docker push` refusé (`denied`)** : credential `registry` sans droit d'écriture, ou image hors du projet (`<registre>/padel365/api` au lieu de `<registre>/padel365/padel365/api`).
* **`No such DSL method 'junit'`** ou **`withCredentials`** : plugin JUnit ou Credentials Binding absent.
* **Erreur de syntaxe du `Jenkinsfile`** (accolade manquante après les ajouts successifs) : le build échoue immédiatement avec `WorkflowScript: … expecting '}'` ; faire relire la structure `pipeline { agent … environment { … } stages { … } post { … } }`.
* **Bloc fourni mal recopié** (`environment` dans `stages`, `post` final avant l'accolade de `stages`) : faire comparer avec l'annexe « `Jenkinsfile` complet » de l'énoncé.
