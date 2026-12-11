# Corrigé formateur — Atelier 07 bis : DevSecOps, version complète

> Confidentiel. Chapitre 8 du programme MG7080, objectif 7. Durée : 1 h.

L'atelier suit exactement les cinq **mises en situation** du programme :

| Mise en situation (programme) | Où dans l'atelier |
| :--- | :--- |
| Ajouter une étape d'analyse SonarQube au pipeline | Exercice 1, étapes 1 et 3 |
| Intégrer une analyse Trivy de l'image conteneurisée | Exercice 2, étapes 1 et 3 |
| Examiner les rapports et corriger un défaut identifié | Exercice 1, étape 2 ; exercice 2, étape 2 |
| Générer un SBOM de l'application | Exercice 3, étape 1 |
| Signer l'image du conteneur avec Cosign | Exercice 3, étapes 2 et 3 |

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 8 min | Étape 0 (le build tourne pendant les consignes) |
| 15 min | Exercice 1 : SonarQube, puis l'étape dans le pipeline |
| 17 min | Exercice 2 : Trivy, correction, puis l'étape dans le pipeline |
| 17 min | Exercice 3 : SBOM et Cosign |
| 3 min | Débrief |

Si l'analyse Maven traîne, passer à l'exercice 2 et lire SonarQube ensuite.

## Préparation

1. Branche `pratique-8.1-depart`, à partir de `main` : ajouter dans `api/pom.xml`, avant le commentaire des tests unitaires, la dépendance ci-dessous, et retirer du `Jenkinsfile` les étapes Qualité, Quality Gate, Scan, SBOM et signature.

```xml
    <dependency>
      <groupId>org.apache.commons</groupId>
      <artifactId>commons-text</artifactId>
      <version>1.9</version>
    </dependency>
```

2. SonarQube : chaque stagiaire crée **son** jeton (*Global Analysis Token*) depuis son compte (énoncé, exercice 1, étape 1.1). Vérifier la veille que le groupe `sonar-users` a les droits *Execute Analysis* et *Create Projects* (Administration → Security → Global Permissions).
3. **La veille, rescanner `main`** : les bases de vulnérabilités changent chaque jour. Le 2 décembre 2026, `main` (Spring Boot 4.0.10, Nginx 1.31) était à 0 HIGH/CRITICAL corrigeable. Auparavant, Spring Boot 4.0.1 en comptait 55 et l'image web 105 : le pipeline ne pouvait pas passer.
4. Maven Central limite les requêtes par adresse IP (429 observés) : prévoir un cache ou un miroir pour toute la salle.

Le `Jenkinsfile` complet attendu en fin d'atelier : [solution/Jenkinsfile](solution/Jenkinsfile) (identique à l'annexe de l'énoncé ; testé dans Jenkins le 8 décembre 2026).

## Corrigé, exercice par exercice

### Étape 0 : préparer l'environnement

```bash
ssh bootstrap
git clone "$GITLAB_URL/padel365/padel365.git" ~/padel365   # « already exists » : déjà cloné
cd ~/padel365
git fetch origin                                        # récupère pratique-8.1-depart
git switch pratique-8.1-depart                          # branche avec commons-text 1.9 et Jenkinsfile sans sécurité
export IMAGE=$REGISTRE/padel365/padel365/api:secu-<prenom>   # le nom de l'image de l'atelier
docker login $REGISTRE -u <identifiant GitLab>          # mot de passe : le jeton GitLab
docker build -t $IMAGE api/                             # construit l'image de départ (1 à 2 min)
```

### Exercice 1 : SonarQube

**Étape 1 : lancer l'analyse** (commandes données)

```bash
export SONAR_HOST_URL=$SONAR_URL       # adresse de SonarQube
read -s SONAR_TOKEN                    # coller le jeton d'analyse, Entrée
export SONAR_TOKEN
docker run --rm -e SONAR_HOST_URL -e SONAR_TOKEN -v "$PWD/api:/src" -v maven-cache:/root/.m2 -w /src \
  maven:3.9-eclipse-temurin-21 \
  mvn -B -q verify org.sonarsource.scanner.maven:sonar-maven-plugin:sonar \
  -Dsonar.projectKey=padel365-<prenom> -Dsonar.projectName=padel365-<prenom> -Dsonar.qualitygate.wait=true
```

*Explication :* Maven compile, lance les 13 tests (couverture JaCoCo), puis envoie le code et le rapport de tests à SonarQube ; `qualitygate.wait=true` fait attendre le verdict. Un Quality Gate refusé fait échouer la commande.

**Si ça bloque :** `401` / `Not authorized` → jeton faux ou expiré. `429 Too Many Requests` → Maven Central limite la salle : patienter, passer à l'exercice 2 et revenir. `docker: permission denied` → rouvrir `ssh bootstrap`.

**Étape 2 : lire le rapport** (navigateur, projet `padel365-<prenom>`)

1. Selon l'analyse du jour ; le 5 décembre 2026 : Quality Gate **Passed**, couverture **54,1 %**.

    *À expliquer si un stagiaire s'étonne de « Passed » avec 54 % :* le Quality Gate *Sonar way* (le seul de l'usine, celui par défaut) a 4 conditions, **toutes sur le code nouveau** : 0 nouveau problème, couverture du code nouveau ≥ 80 %, duplication du code nouveau ≤ 3 %, 100 % des points sensibles de sécurité revus. Lors de la **première** analyse d'un projet, il n'y a pas encore de « code nouveau » (tout est la référence de départ) : les conditions ne s'appliquent à rien, le verdict est **Passed**. Elles jugeront chaque modification suivante. C'est voulu : on n'exige pas de reprendre tout l'ancien code, on exige que le nouveau soit propre (« Clean as You Code »).
2. Le 5 décembre 2026 : **aucun** problème ouvert (Security, Reliability, Maintainability à 0, note A). Réponse attendue : non, un Quality Gate vert ne garantit pas que l'application est sûre ; SonarQube juge le code écrit par l'équipe, pas les bibliothèques ni l'image (rôle de Trivy, exercice 2). Si des problèmes apparaissent (nouvelles règles), faire lire fichier, ligne et explication de la règle.
3. **Non.** La bibliothèque est déclarée dans **`api/pom.xml`**, lignes 67 à 69 de la branche `pratique-8.1-depart` :

    ```bash
    grep -n -A1 "commons-text" api/pom.xml
    # 68:      <artifactId>commons-text</artifactId>
    # 69-      <version>1.9</version>
    ```

    *Explication :* l'usine utilise **SonarQube Community Build** (version 26.10, gratuite et open source). Elle analyse **le code écrit par l'équipe** (bugs, failles dans notre code, code confus), mais **pas les failles connues des bibliothèques** utilisées : cette fonction (*SCA*, analyse des dépendances) est réservée aux éditions payantes. D'où Trivy à l'exercice 2, qui trouve CVE-2022-42889 dans `commons-text` 1.9. Autres limites de la Community, utiles à citer : une seule branche analysée (pas d'analyse des branches ni des Merge Requests), pas de rapports de conformité (OWASP, PCI).

**Étape 3 : ajouter l'analyse au pipeline** : le stagiaire colle les étapes `Qualité`, `Quality Gate` et `Rapport qualité` (données) juste après `Tests`, puis `grep -n "stage(" Jenkinsfile`.

*`Rapport qualité`, à expliquer :* après le verdict, trois appels à l'API web de SonarQube (`api/qualitygates/project_status`, `api/measures/component`, `api/issues/search`) écrivent le verdict, les mesures et les problèmes dans `rapports/`, avec `report-task.txt` (fiche de l'analyse) ; `archiveArtifacts` les range **avec le build**. Intérêt : une trace datée et attachée au build, même si le projet SonarQube est réanalysé ou réinstallé (audit, preuve de conformité). `withSonarQubeEnv` fournit `$SONAR_HOST_URL` et `$SONAR_AUTH_TOKEN` : aucun secret écrit. L'étape est avant `Scan` : le rapport existe aussi pour un build qui échoue ensuite.

4. **Pourquoi avant la construction des images ?** Si le code est refusé, inutile de construire et publier une image : on arrête au plus tôt (*shift-left*), on gagne du temps et rien de mauvais n'atteint le registre. C'est `waitForQualityGate abortPipeline: true` qui arrête tout.

**Si ça bloque :** l'ordre affiché par `grep -n "stage("` n'est pas `Tests`, `Qualité`, `Quality Gate`, `Images` → les blocs ont été collés au mauvais endroit, ou une accolade `}` a été perdue au collage : rouvrir `micro Jenkinsfile`. Dans Jenkins, `No plugin found for prefix 'sonar'` → ancienne version de l'énoncé (`mvn -B sonar:sonar`) : utiliser le nom complet du plugin.

### Exercice 2 : Trivy

**Étape 1 : scanner l'image** (commande donnée et expliquée dans l'énoncé)

```bash
trivy image --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 $IMAGE
echo $?                                                  # 1
```

| Exigence de l'énoncé | Option |
| :--- | :--- |
| que les vulnérabilités | `--scanners vuln` |
| élevé et critique | `--severity HIGH,CRITICAL` |
| ignorer celles sans correctif | `--ignore-unfixed` |
| échouer si une faille reste | `--exit-code 1` |

1. `org.apache.commons:commons-text` (dans `app.jar`), **CVE-2022-42889**, **CRITICAL** (exécution de code à distance, « Text4Shell »).
2. Installée **1.9** ; corrigée en **1.10.0** (colonne *Fixed Version*).
3. Jenkins **arrêterait le pipeline** : code retour 1 = étape en échec, l'image n'est jamais publiée.

**Étape 2 : ajouter le scan au pipeline** : le stagiaire colle l'étape `Scan` (donnée) entre `Images` et `Publier`, vérifie l'ordre, puis lit `git show origin/main:Jenkinsfile`.

4. **Pourquoi avant la publication ?** Une image vulnérable ne doit **jamais** atteindre le registre : une fois publiée, n'importe qui (Argo CD, un collègue) peut la déployer.
5. `trivy fs --scanners secret --offline-scan --exit-code 1 .` cherche des **secrets oubliés** (clés, mots de passe) dans le code du dépôt. L'équipe ajoute aussi `trivy config` sur les Dockerfile (mauvaises configurations).

Ordre attendu : `Build`, `Tests`, `Qualité`, `Quality Gate`, `Rapport qualité`, `Images`, `Scan`, `Publier`, `Déployer (GitOps)`.

**Étape 3 : pousser : le pipeline doit échouer** (commandes données)

```bash
git switch -c feature/ci-secu-testeur
git add Jenkinsfile                                   # commons-text est VOLONTAIREMENT encore en 1.9
git commit -m "ci(testeur): étapes Qualité, Quality Gate et Scan"
git push -u origin feature/ci-secu-testeur
```

Jenkins → `padel365` → branche → build **#1** : **croix rouge**. *Console Output* : `Quality gate is 'OK'` ; à `(Scan)`, `commons-text … CVE-2022-42889 … CRITICAL … 1.9 … 1.10.0` ; `ERROR: script returned exit code 1` ; `Stage "Publier" skipped due to earlier failure(s)` ; `Finished: FAILURE`.

6. À **`Scan`**. Le Quality Gate est passé, parce que SonarQube juge **le code écrit par l'équipe**, qui est correct ; la faille est dans une **bibliothèque**, et seul Trivy la voit. Chaque garde-fou attrape ce que l'autre ne voit pas.
7. **Non.** Preuve : `Stage "Publier" skipped due to earlier failure(s)`. L'image vulnérable n'atteint jamais le registre : c'est le but du shift-left.

**Étape 4 : corriger, puis voir le pipeline réussir** (commandes données)

```bash
sed -i 's#<version>1.9</version>#<version>1.10.0</version>#' api/pom.xml   # monte commons-text
grep -n -A1 "commons-text" api/pom.xml                                      # vérifie : 1.10.0
docker build -t $IMAGE api/                                                 # reconstruit sous le même nom
trivy image --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 $IMAGE
echo $?                                                                      # 0
```

*Explication :* « corriger un défaut identifié » = lire le rapport (bibliothèque, version installée, version corrigée), monter la version, reconstruire, **re-scanner pour prouver**. D'autres failles hors `commons-text` → publiées depuis la préparation : décider ensemble (monter la version, ou exception documentée dans `.trivyignore`).

**Si ça bloque :** le second scan renvoie encore `1` sur `commons-text` → l'image n'a pas été reconstruite (`docker build` oublié) ou le `sed` n'a rien changé (`grep -n -A1 commons-text api/pom.xml`).

Puis, pour le pipeline :

```bash
git add api/pom.xml
git commit -m "fix(testeur): commons-text 1.10.0 (CVE-2022-42889)"
git push                                              # Jenkins lance le build #2
```

Jenkins : build **#2** **vert**, au-dessus du #1 rouge ; page de la branche : « SonarQube Quality Gate : Padel365 API **Passed** ». *Console Output* : `(Scan)` avec des `0` pour `api` et `web`, `Stage "Publier" skipped due to when conditional`, `Finished: SUCCESS`.

8. **Jenkins**, déclenché par chaque **push** : GitLab prévient Jenkins (webhook), qui lit le `Jenkinsfile` de la branche et exécute les étapes écrites par le stagiaire. Plus personne n'a à penser à lancer les contrôles.
9. Build #1 : `skipped due to earlier failure(s)`, sautée **à cause de l'échec** de `Scan`. Build #2 : `skipped due to when conditional`, sautée **par règle** : l'équipe ne publie que depuis `main` (condition `when` du `Jenkinsfile`). Une branche `feature/` vérifie, elle ne livre pas.

*À dire :* le projet SonarQube du pipeline s'appelle `padel365-api` (clé écrite dans `pom.xml`) ; celui de l'exercice 1 s'appelait `padel365-<prenom>` (clé passée à la main) : deux projets différents dans SonarQube.

**Si ça bloque :** la branche n'apparaît pas dans Jenkins → son nom ne commence pas par `feature/ci-` ; attendre une minute et rafraîchir. `No plugin found for prefix 'sonar'` → ancienne version de l'énoncé : `mvn -B org.sonarsource.scanner.maven:sonar-maven-plugin:sonar`. Build #2 encore rouge à `Scan` → le `pom.xml` corrigé n'a pas été commité (`git show HEAD:api/pom.xml`). Branche déjà utilisée lors d'un essai précédent → Jenkins continue la numérotation (#3, #4…) : sans importance.

### Exercice 3 : SBOM et Cosign

**Étape 1 : générer le SBOM** (commandes données et expliquées dans l'énoncé)

```bash
trivy image --format cyclonedx -o sbom.cdx.json $IMAGE     # l'inventaire au format CycloneDX
ls -lh sbom.cdx.json                                       # ~ 240 Ko
grep -c '"type": "library"' sbom.cdx.json                  # ~ 170 composants (168 le 8 décembre 2026)
grep -A1 '"name": "commons-text"' sbom.cdx.json            # "version": "1.10.0"
```

*Explication :* le SBOM est la **liste des ingrédients** de l'image : chaque bibliothèque et paquet, avec sa version. Même outil que le scan (`trivy image`), mais il **liste** au lieu de chercher des failles. Dans le fichier, la ligne `"version"` suit toujours la ligne `"name"` d'un composant : d'où `grep -A1`.

1. **`1.10.0`** : la version corrigée à l'exercice 2. Le SBOM prouve que la correction est bien **dans l'image**, pas seulement dans le `pom.xml`.
2. `grep -A1 '"name": "jackson-databind"' sbom.cdx.json` : rien ne s'affiche → l'image n'utilise pas cette bibliothèque ; une ligne `"version"` s'affiche → elle l'utilise, dans cette version, à comparer avec l'alerte. Faire remarquer : on n'a même pas besoin de l'image, le fichier suffit ; en entreprise, on garde le SBOM de chaque version livrée, et on cherche dans tous à la fois.

**Étape 2 : publier et signer** (commandes données)

```bash
docker push $IMAGE                                        # dernière ligne : digest: sha256:…
export REF=$REGISTRE/padel365/padel365/api@sha256:…       # l'empreinte copiée, sans le tag
read -s COSIGN_PASSWORD ; export COSIGN_PASSWORD
cosign generate-key-pair                                  # cosign.key (privée), cosign.pub (publique)
cosign signing-config create > sans-journal.json          # pas de journal public Sigstore
cosign sign --yes --key cosign.key --signing-config sans-journal.json $REF
cosign attest --yes --key cosign.key --signing-config sans-journal.json --type cyclonedx --predicate sbom.cdx.json $REF
```

*Explication :* on signe une **empreinte** (`sha256:…`, le contenu exact), jamais un tag (une étiquette que l'on peut déplacer). `attest` attache le SBOM à l'image, signé lui aussi.

**Si ça bloque :** `blob unknown to registry` au `docker push` → `bootstrap` installé avant le 5 décembre 2026 : `echo BUILDX_NO_DEFAULT_ATTESTATIONS=1 | sudo tee -a /etc/environment`, puis rouvrir `ssh bootstrap`. `REF` vide ou faux → recopier l'empreinte de la **dernière** ligne de `docker push`, sans le tag. Cosign redemande un mot de passe → `export COSIGN_PASSWORD` oublié.

**Étape 3 : vérifier** (commandes données et expliquées dans l'énoncé)

```bash
cosign verify --key cosign.pub --insecure-ignore-tlog=true $REF       # signature valide, code 0
docker build --label attaque=oui -t $IMAGE api/                        # l'« attaquant » : une autre image…
docker push $IMAGE                                                     # … poussée sous le même tag
cosign verify --key cosign.pub --insecure-ignore-tlog=true $IMAGE      # par le tag : no signatures found, code 10
cosign verify --key cosign.pub --insecure-ignore-tlog=true $REF        # par l'empreinte d'origine : valide
```

*Partie « Pour aller plus loin » (facultative dans l'énoncé) :* **par le tag** : `no signatures found` ; le tag désigne maintenant une autre empreinte, jamais signée. **Par l'empreinte d'origine** : signature valide, l'image signée n'a pas changé. Conclusion : on déploie et on vérifie **par empreinte**.
1. **Non** : la signature garantit **l'origine** (c'est bien nous) et **l'intégrité** (rien n'a changé), pas l'absence de faille. C'est le rôle de Trivy.
2. Interroger les **SBOM** de toutes les images : on cherche la bibliothèque et sa version, en une requête.

**Étape 4 : nettoyer** : `rm -f cosign.key cosign.pub sbom.cdx.json sans-journal.json` puis `unset SONAR_TOKEN COSIGN_PASSWORD`. La clé privée ne reste jamais sur une machine partagée ; dans l'usine, elle est dans les credentials Jenkins (`cosign-key`, `cosign-pass`).

## Testé

**Étape `Rapport qualité`, testée le 8 décembre 2026** (compte `testeur`, blocs copiés de l'énoncé, branche `feature/ci-secu-rapport`) : build **#1 SUCCESS**, `Archiving artifacts` ; 4 artefacts : `sonar-verdict.json` (`"status":"OK"`), `sonar-mesures.json` (couverture 54.1, 0 bug, 0 vulnérabilité, 0 code smell, 644 lignes), `sonar-problemes.json` (`"total":0`), `sonar-analyse.txt` (`projectKey=padel365-api`, `dashboardUrl=http://sonarqube:9000/…`, adresse interne à Jenkins). Ordre des étapes conforme à l'énoncé. Branche supprimée.

**Pipeline échec puis succès, rejoué le 8 décembre 2026** (compte `testeur`, branche `pratique-8.1-depart` réelle, blocs de l'énoncé insérés tels quels, branche neuve `feature/ci-secu-demo`) : push avec `commons-text` 1.9 → build **#1 FAILURE** : `Quality gate is 'OK'`, `Scan` trouve CVE-2022-42889 (CRITICAL, 1.9 → 1.10.0), `ERROR: script returned exit code 1`, `Publier` sautée « due to earlier failure(s) » ; push de la correction 1.10.0 → build **#2 SUCCESS** : `Scan` 0 faille (`api`, `web`), `Publier` sautée « due to when conditional », page de la branche « Quality Gate Passed ». Branches de test supprimées.

**Rejoué sur l'usine réelle le 7 décembre 2026, après allègement** (compte `testeur2`, branche `pratique-8.1-depart` réelle, blocs copiés tels quels depuis l'énoncé) : `Jenkinsfile` de départ = `Build`, `Tests`, `Images`, `Publier`, `Déployer (GitOps)` ; analyse Maven + SonarQube en 67 s, Quality Gate `OK`, couverture 54,1 %, 0 bug, 0 vulnérabilité ; Trivy : CVE-2022-42889 seule (code 1), corrigée en 1.10.0 (code 0) ; ordre après insertion : `Build`, `Tests`, `Qualité`, `Quality Gate`, `Images`, `Scan`, `Publier`, `Déployer (GitOps)` (numéros de ligne identiques à l'énoncé) ; SBOM 169 composants, `commons-text 1.10.0` ; signature et attestation (code 0), vérification par empreinte (code 0), tag remplacé refusé (`no signatures found`, code 10).

**Pipeline Jenkins réel** (branche `feature/ci-secu-testeur2`, `Jenkinsfile` du stagiaire) : build 1 **en échec** à l'étape `Qualité` : `No plugin found for prefix 'sonar'` (le Maven de Jenkins ne connaît pas le raccourci `sonar:`). **Corrigé** : le plugin est appelé par son nom complet (`mvn -B org.sonarsource.scanner.maven:sonar-maven-plugin:sonar`), dans l'énoncé et sur `main` (MR 14, fusionnée le 7 décembre 2026). Build 2 : **SUCCESS** (`Qualité`, `Quality Gate` passé, `Scan` sans faille ; `Publier` et `Déployer` sautés, normal sur une branche `feature/`). Les branches `pratique-2.1`, `3.1`, `4.2`, `6.1` et `9.1-depart` gardent l'ancienne ligne : sans effet, Jenkins ne les exécute dans aucun atelier.

Trivy 0.76.2, Cosign 3.1.4 (versions d'`outils-devops.sh`), registre local : scan vulnérable (code 1, une seule CRITICAL) puis à jour (code 0), SBOM CycloneDX, signature, attestation, vérification, refus après remplacement du tag (code 10).

**Rejoué sur l'usine réelle le 5 décembre 2026** (compte `adam`, `bootstrap`, SonarQube 26.10) : analyse Maven + SonarQube menée à son terme en 74 s (Quality Gate `OK`, couverture 54,1 %, jeton utilisateur généré par le stagiaire lui-même) ; Trivy : CVE-2022-42889 seule CRITICAL (code 1), corrigée en 1.10.0 (code 0) ; SBOM de 169 composants ; `docker push`, signature, attestation et vérification sur le registre GitLab ; tag remplacé refusé (code 10), empreinte d'origine valide.

**Problème trouvé et corrigé :** sur `bootstrap` (Docker 29, magasin d'images containerd), `docker push` vers le registre GitLab échouait (`blob unknown to registry`) : Docker publie un index OCI avec une attestation de provenance que le registre refuse. `outils-devops.sh` (Atelier 00) pose désormais `BUILDX_NO_DEFAULT_ATTESTATIONS=1` dans `/etc/environment`. Sur un `bootstrap` installé avant le 5 décembre 2026 : `echo BUILDX_NO_DEFAULT_ATTESTATIONS=1 | sudo tee -a /etc/environment`, puis rouvrir `ssh bootstrap`.

**Étape `Scan` dans Jenkins** (exercice 2, étape 3), testée le 5 décembre 2026 sur une branche `feature/ci-secu-adam` : build rouge à l'étape `Scan` sur CVE-2022-42889 (`Publier` sautée), vert après passage à `commons-text` 1.10.0 (images `api` et `web` sans HIGH/CRITICAL corrigeable). Le job `padel365` n'indexe que les branches `feature/ci-*` : une démonstration en salle doit utiliser ce préfixe.

## Modifications de Padel365

* `api/pom.xml` : Spring Boot 4.0.1 → 4.0.10 (13 tests passent) ; `apk upgrade` dans les deux Dockerfile ; Nginx 1.28 → 1.31, `USER 101` explicite.
* `Jenkinsfile` : `trivy fs` limité aux secrets et hors ligne ; `trivy config` sur les seuls Dockerfile (le chart n'a pas `readOnlyRootFilesystem` et échouait) ; Cosign sans journal public.
