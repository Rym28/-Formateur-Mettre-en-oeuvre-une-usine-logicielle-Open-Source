# Corrigé formateur — Atelier 04 : Intégration continue avec Jenkins

> Confidentiel : à diffuser uniquement en fin d'atelier. Chapitre 5 du programme MG7080, objectif 4. Durée : 1 h.

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 5 min | Étape 0 : clone, branche `feature/ci-<prenom>` |
| 12 min | Exercice 1 : pipeline minimal, premier push, premier build déclenché par le webhook |
| 12 min | Exercice 2 : Build + Tests, rapport de tests |
| 20 min | Exercice 3 : `environment`, étapes Image et Publier, `docker pull` depuis `bootstrap` |
| 6 min | « À retenir », débrief |

Version allégée : tout le code est donné, et l'atelier se limite à trois objectifs (écrire un `Jenkinsfile` déclaratif, déclencher le pipeline par un push, publier l'image). La version précédente, avec les commandes à écrire, le test cassé puis `git revert` et la comparaison avec GitHub Actions et GitLab CI, est l'[Atelier 04 bis](../04-bis-Integration-Continue-Jenkins-complet/README.md).

Le premier build de chaque stagiaire télécharge les dépendances Maven (environ 1 à 2 min) ; les suivants profitent du cache `~/.m2` de l'agent. Lancer le premier push de l'exercice 1 dès que possible.

## Ce que fait le stagiaire

* **Tout est fourni** : le pipeline minimal, les étapes `Build`, `Tests`, `Image` et `Publier`, le bloc `environment` et le bloc final `post`. Le stagiaire recopie chaque bloc à sa place, commite, pousse et observe Jenkins. Rien n'est à trouver.
* L'effort porte sur la **structure** du `Jenkinsfile` (où placer chaque bloc) et sur la **lecture** de Jenkins : déclenchement par le webhook, journal, page **Tests**, artefact, image dans le registre.
* Solution : [solution/Jenkinsfile](solution/Jenkinsfile), identique à l'annexe de l'énoncé (prénom `lea`). **Jouée dans le Jenkins de l'usine le 7 décembre 2026** (branche `feature/ci-testeur`, build #2 `SUCCESS` : 13 tests, `Login Succeeded` avec mot de passe masqué `****`, image `ci-testeur-29ea1604` publiée, JAR archivé). **Rejouée le 10 décembre 2026 en tant que `testeur`** (étapes données de l'énoncé, recopiées telles quelles, poussées une à une sur `feature/ci-testeur`) : image `ci-testeur-81988ce5` publiée et récupérée par `docker pull` depuis `bootstrap` ; le commit qui portait encore la régression de `ScoreTest` (`e3fce49b`) n'a publié aucune image : la chaîne s'est bien arrêtée aux tests. **Version allégée rejouée le 10 décembre 2026** (`testeur`, branche `feature/ci-testeur` recréée) : le `Jenkinsfile` reconstitué uniquement à partir des blocs de l'énoncé, insérés à leur place, est identique à l'annexe ; trois pushes (minimal, Build + Tests, complet) ; image `ci-testeur-2ed29190` publiée et récupérée par `docker pull`.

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

Pour chaque étape : les commandes, puis les réponses aux questions.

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

Les deux étapes sont données dans l'énoncé : le stagiaire les recopie après `Outils`.

```bash
git commit -am "ci: build et tests"
git push
```

Page du build → **Tests** : 13 tests, aucun échec.

1. 13 tests : 10 dans `ScoreTest` (dont les cas paramétrés), 1 dans `ClassementServiceTest`, 2 dans `VersionControllerTest`.
2. Les tests sont lancés à l'étape suivante (`mvn verify`) : une étape = une responsabilité, et le journal montre clairement si c'est la compilation ou les tests qui échouent.

### Exercice 3 : construire et publier l'image

**Étape 1 : nommer l'image** : bloc `environment` fourni, recopié après `agent` avec le prénom du stagiaire. Erreur fréquente : bloc collé dans `stages` au lieu d'être au même niveau que `agent`.

**Étapes 2 et 3 : construire et publier l'image** : les étapes `Image` (`docker build -t $IMAGE_API api/`) et `Publier` (`docker push $IMAGE_API` dans le bloc `withCredentials`) sont données, comme le bloc final `post`. Puis :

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

Le `Jenkinsfile` de `main` est le pipeline complet (Qualité, Quality Gate, Scan, SBOM et signature, Déployer) : il sert aux Ateliers 06 et 07. Ses étapes `Publier` et suivantes ne s'exécutent que sur `main`.

## Points de vigilance

* **Le webhook ne déclenche rien** : vérifier dans GitLab (*Settings* → *Webhooks* → *Recent events*) le code de réponse de Jenkins, puis l'URL et le jeton. En secours, le stagiaire peut lancer un scan depuis la page du job.
* **`docker push` refusé (`denied`)** : credential `registry` sans droit d'écriture, ou image hors du projet (`<registre>/padel365/api` au lieu de `<registre>/padel365/padel365/api`).
* **`No such DSL method 'junit'`** ou **`withCredentials`** : plugin JUnit ou Credentials Binding absent.
* **Erreur de syntaxe du `Jenkinsfile`** (accolade manquante après les ajouts successifs) : le build échoue immédiatement avec `WorkflowScript: … expecting '}'` ; faire relire la structure `pipeline { agent … environment { … } stages { … } post { … } }`.
* **Bloc fourni mal recopié** (`environment` dans `stages`, `post` final avant l'accolade de `stages`) : faire comparer avec l'annexe « `Jenkinsfile` complet » de l'énoncé.
