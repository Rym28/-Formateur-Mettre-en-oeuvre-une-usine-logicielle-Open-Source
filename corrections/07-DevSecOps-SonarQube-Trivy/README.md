# Corrigé formateur — Atelier 07 : DevSecOps

> Confidentiel. Chapitre 8 du programme MG7080, objectif 7. Version guidée : tout est donné ; la version complète (analyse SonarQube manuelle, étape `Rapport qualité`) est l'Atelier 07 bis.

L'atelier couvre les cinq **mises en situation** du programme :

| Mise en situation (programme) | Où dans l'atelier |
| :--- | :--- |
| Ajouter une étape d'analyse SonarQube au pipeline | Exercice 1, étape 1 (`Qualité`, `Quality Gate`) |
| Intégrer une analyse Trivy de l'image conteneurisée | Exercice 1, étape 1 (`Scan`) ; exercice 2, étape 1 |
| Examiner les rapports et corriger un défaut identifié | Exercice 1, étape 2 ; exercice 2, étape 2 |
| Générer un SBOM de l'application | Exercice 3, étape 1 |
| Signer l'image du conteneur avec Cosign | Exercice 3, étapes 2 et 3 |

En résumé : les trois étapes de contrôle sont collées d'un coup, le pipeline échoue sur la faille, le stagiaire la trouve et la corrige, puis inventorie et signe l'image.

## Préparation

1. Branche `pratique-8.1-depart` (existante) : `commons-text` 1.9 dans `api/pom.xml` ; `Jenkinsfile` sans `Qualité`, `Quality Gate` ni `Scan`.
2. **Comptes Jenkins** des stagiaires créés et transmis (nouveau prérequis de l'énoncé). Aucun jeton SonarQube à créer : Jenkins utilise le sien (`withSonarQubeEnv('sonar')`).
3. **La veille, rescanner `main`** : les bases de vulnérabilités changent chaque jour. Le 2 décembre 2026, `main` (Spring Boot 4.0.10, Nginx 1.31) était à 0 HIGH/CRITICAL corrigeable.
4. Maven Central limite les requêtes par adresse IP (429 observés) : prévoir un cache ou un miroir pour toute la salle.

Le `Jenkinsfile` complet attendu : [solution/Jenkinsfile](solution/Jenkinsfile) (identique à l'annexe de l'énoncé).

## Corrigé, exercice par exercice

### Étape 0 : préparer l'environnement

```bash
git clone "$GITLAB_URL/padel365/padel365.git" ~/padel365-secu   # dossier à part : ~/padel365 (Atelier 05, état OpenTofu) intact
cd ~/padel365-secu && git switch pratique-8.1-depart
grep -n -A1 "commons-text" api/pom.xml                            # 68 commons-text / 69 1.9
export IMAGE=$REGISTRE/padel365/padel365/api:secu-<prenom>
docker login $REGISTRE                                            # identifiants déjà enregistrés : Login Succeeded
```

### Exercice 1 : ajouter les contrôles, le pipeline échoue

**Étape 1** : `Qualité` et `Quality Gate` collées après `Tests`, `Scan` entre `Images` et `Publier`. Ordre attendu : `Build`, `Tests`, `Qualité`, `Quality Gate`, `Images`, `Scan`, `Publier`, `Déployer (GitOps)`.

*À expliquer si un stagiaire s'étonne de « Passed » :* le Quality Gate *Sonar way* a 4 conditions, **toutes sur le code nouveau** (0 nouveau problème, couverture ≥ 80 %, duplication ≤ 3 %, points sensibles revus). À la première analyse, il n'y a pas de « code nouveau » : verdict **Passed** (« Clean as You Code »). Couverture observée : 54,1 %.

**Étape 2** : branche `feature/ci-secu-<prenom>`, push → build **#1** : `Quality gate is 'OK'` ; `(Scan)` : `commons-text … CVE-2022-42889 … CRITICAL … 1.9 … 1.10.0` ; `ERROR: script returned exit code 1` ; `Stage "Publier" skipped due to earlier failure(s)` ; `Finished: FAILURE`.

1. À **`Scan`**. Le Quality Gate est passé parce que SonarQube juge **le code écrit par l'équipe**, qui est correct ; la faille est dans une **bibliothèque**.
2. **Non.** SonarQube **Community Build** (26.10) n'analyse pas les failles connues des bibliothèques (*SCA*, réservée aux éditions payantes). D'où Trivy. Autres limites à citer : une seule branche analysée, pas de rapports de conformité (OWASP, PCI).
3. **Non.** Preuve : `Stage "Publier" skipped due to earlier failure(s)`.

**Si ça bloque :** ordre des étapes faux → blocs mal placés ou accolade perdue : `micro Jenkinsfile`. Branche absente de Jenkins → nom sans le préfixe `feature/ci-` ; attendre une minute. `No plugin found for prefix 'sonar'` → ancienne ligne `mvn sonar:sonar` : nom complet du plugin. Pas de compte Jenkins → le formateur montre la console sur son écran.

### Exercice 2 : trouver et corriger

**Étape 1** : `trivy image --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 $IMAGE` → `commons-text (app.jar)`, **CVE-2022-42889** (« Text4Shell », exécution de code à distance), **CRITICAL**, 1.9 → 1.10.0 ; `echo $?` → `1`.

**Étape 2** : `sed` en 1.10.0, rebuild, rescan → `0`. Commit, `git push` → build **#2** vert ; page de la branche « Quality Gate **Passed** » ; console : `Scan` à `0` pour `api` et `web`, `Stage "Publier" skipped due to when conditional`, `Finished: SUCCESS`.

1. **Jenkins**, déclenché par chaque **push** (webhook GitLab), qui exécute le `Jenkinsfile` de la branche.
2. Build #1 : sautée **à cause de l'échec** de `Scan`. Build #2 : sautée **par règle** (`when { branch 'main' }`) : une branche `feature/` vérifie, elle ne livre pas.

D'autres failles que `commons-text` → publiées depuis la préparation : décider ensemble (monter la version, ou exception documentée dans `.trivyignore`).

**Si ça bloque :** rescan encore à `1` → `docker build` oublié, ou `sed` sans effet (`grep -n -A1 commons-text api/pom.xml`). Build #2 rouge à `Scan` → `pom.xml` non commité (`git show HEAD:api/pom.xml`).

### Exercice 3 : SBOM et Cosign

Tout se fait dans `~/signature` : clés et SBOM hors du dépôt, impossibles à commiter.

1. SBOM : ~170 composants (168 le 8 décembre 2026), `commons-text` **1.10.0** : la correction est bien **dans l'image**.
2. Question `jackson-databind` : `grep -A1 '"name": "jackson-databind"' sbom.cdx.json` ; rien → non concerné ; une ligne `"version"` → concerné dans cette version.
3. Signature : `cosign verify` → `WARNING: Skipping tlog verification…` (normal, aucun journal public), `The following checks were performed…`, code `0`.
4. **Non** : la signature garantit l'**origine** et l'**intégrité**, pas l'absence de faille (rôle de Trivy).
5. Un tag est une étiquette déplaçable ; l'empreinte est calculée sur le contenu.

*Bonus attaquant :* par le tag → `no signatures found`, code 10 ; par l'empreinte d'origine → code 0. **Après le bonus, le tag `secu-<prenom>` désigne l'image de l'attaquant** : sans conséquence (tag propre au stagiaire, jamais déployé), mais à dire.

**Si ça bloque :** `blob unknown to registry` au `docker push` → `bootstrap` installé avant le 5 décembre 2026 : `echo BUILDX_NO_DEFAULT_ATTESTATIONS=1 | sudo tee -a /etc/environment`, puis rouvrir `ssh bootstrap`. `REF` vide → recopier l'empreinte de la **dernière** ligne de `docker push`, sans le tag. Cosign redemande un mot de passe → `export COSIGN_PASSWORD` oublié.

**Nettoyage :** `cd ~ && rm -rf ~/signature ; unset COSIGN_PASSWORD`. Dans l'usine, la clé est dans les credentials Jenkins (`cosign-key`, `cosign-pass`).

## Testé

**Version guidée (10 décembre 2026)** : réorganisation de la version complète (désormais Atelier 07 bis, réservé au formateur) ; mêmes commandes, mêmes blocs `Jenkinsfile`, déjà rejoués ci-dessous. Retirés : l'analyse SonarQube manuelle (jeton, `docker run maven`), l'étape `Rapport qualité`. Corrigés : compte Jenkins dans les prérequis, clone dans `~/padel365-secu` (l'ancien « repartir de zéro » supprimait `~/padel365` et l'état OpenTofu de l'Atelier 05), fichiers Cosign rangés dans `~/signature` hors du dépôt, `docker login` sans `-u`, ligne `WARNING: Skipping tlog verification` annoncée.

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
