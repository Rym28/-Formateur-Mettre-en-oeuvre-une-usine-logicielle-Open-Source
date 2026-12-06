# Corrigé formateur — Atelier 07 : DevSecOps

> Confidentiel. Chapitre 8 du programme MG7080, objectif 7. Durée : 1 h.

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 8 min | Étape 0 (le build tourne pendant les consignes) |
| 12 min | Exercice 1 : SonarQube |
| 15 min | Exercice 2 : Trivy et correction |
| 17 min | Exercice 3 : SBOM et Cosign |
| 8 min | Exercice 4 et débrief |

Si l'analyse Maven traîne, passer à l'exercice 2 et lire SonarQube ensuite.

## Ce que le stagiaire doit trouver

Le stagiaire écrit lui-même ; aider en renvoyant à l'indice suivant, jamais à la solution.

* Scan : `trivy image --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 $IMAGE`.
* Secrets : `trivy fs --scanners secret --offline-scan --exit-code 1 .` (une fausse clé `AKIA…` est détectée, code 1 : vérifié).
* SBOM : `trivy image --format cyclonedx -o sbom.cdx.json $IMAGE` ; `micro sbom.cdx.json`, `Ctrl+F` `commons-text` : version `1.10.0`. Empreinte : copiée depuis la dernière ligne de `docker push` (`digest: sha256:…`), `export REF=$REGISTRE/padel365/padel365/api@sha256:…`.
* Vérification : `cosign verify --key cosign.pub --insecure-ignore-tlog=true $REF`.
* L'étape `Scan` attendue est celle du `Jenkinsfile` de `main`.

## Préparation

1. Branche `pratique-8.1-depart`, à partir de `main` : ajouter dans `api/pom.xml`, avant le commentaire des tests unitaires, la dépendance ci-dessous, et retirer du `Jenkinsfile` les étapes Qualité, Quality Gate, Scan, SBOM et signature.

```xml
    <dependency>
      <groupId>org.apache.commons</groupId>
      <artifactId>commons-text</artifactId>
      <version>1.9</version>
    </dependency>
```

2. SonarQube : créer un jeton d'analyse global (*Global Analysis Token*) pour la session, avec le droit de créer des projets.
3. **La veille, rescanner `main`** : les bases de vulnérabilités changent chaque jour. Le 2 décembre 2026, `main` (Spring Boot 4.0.10, Nginx 1.31) était à 0 HIGH/CRITICAL corrigeable. Auparavant, Spring Boot 4.0.1 en comptait 55 et l'image web 105 : le pipeline ne pouvait pas passer.
4. Maven Central limite les requêtes par adresse IP (429 observés) : prévoir un cache ou un miroir pour toute la salle.

## Réponses

**Exercice 1** : 1. Selon l'analyse du jour ; le 5 décembre 2026 : Quality Gate **Passed**, couverture 54,1 %. 2. Le 5 décembre 2026 : **aucun** problème ouvert (Security, Reliability, Maintainability à 0, note A). Réponse attendue alors : non, SonarQube juge le code écrit par l'équipe, pas les failles des bibliothèques ni l'image ; c'est le rôle de Trivy (exercice 2). Si des problèmes apparaissent (nouvelles règles), faire lire fichier, ligne et explication de la règle. 3. Non : SonarQube Community analyse le code, pas les failles connues des dépendances.

**Exercice 2** : 1. `commons-text`, CVE-2022-42889, CRITICAL (exécution de code à distance). 2. 1.9 ; corrigée en 1.10.0. 3. Il arrête le pipeline : l'image n'est jamais publiée.

**Exercice 3** : 1. Tag : `no signatures found`, il désigne désormais une autre empreinte. Empreinte : signature valide. 2. Non, elle garantit l'origine et l'intégrité. 3. Interroger les SBOM de toutes les images.

**Exercice 4** : 1. Qualité, Quality Gate, Images, Scan, Publier, SBOM et signature ; une image vulnérable ne doit pas atteindre le registre. 2. `waitForQualityGate abortPipeline: true`. 3. Du magasin de credentials Jenkins (`cosign-key`, `cosign-pass`).

## Testé

Trivy 0.76.2, Cosign 3.1.4 (versions d'`outils-devops.sh`), registre local : scan vulnérable (code 1, une seule CRITICAL) puis à jour (code 0), SBOM CycloneDX, signature, attestation, vérification, refus après remplacement du tag (code 10).

**Rejoué sur l'usine réelle le 5 décembre 2026** (compte `adam`, `bootstrap`, SonarQube 26.10) : analyse Maven + SonarQube menée à son terme en 74 s (Quality Gate `OK`, couverture 54,1 %, jeton utilisateur généré par le stagiaire lui-même) ; Trivy : CVE-2022-42889 seule CRITICAL (code 1), corrigée en 1.10.0 (code 0) ; fausse clé `AKIA…` détectée (code 1) ; SBOM de 169 composants ; `docker push`, signature, attestation et vérification sur le registre GitLab ; tag remplacé refusé (code 10), empreinte d'origine valide.

**Problème trouvé et corrigé :** sur `bootstrap` (Docker 29, magasin d'images containerd), `docker push` vers le registre GitLab échouait (`blob unknown to registry`) : Docker publie un index OCI avec une attestation de provenance que le registre refuse. `outils-devops.sh` (Atelier 00) pose désormais `BUILDX_NO_DEFAULT_ATTESTATIONS=1` dans `/etc/environment`. Sur un `bootstrap` installé avant le 5 décembre 2026 : `echo BUILDX_NO_DEFAULT_ATTESTATIONS=1 | sudo tee -a /etc/environment`, puis rouvrir `ssh bootstrap`.

**Étape `Scan` dans Jenkins** (exercice 4), testée le 5 décembre 2026 sur une branche `feature/ci-secu-adam` : build rouge à l'étape `Scan` sur CVE-2022-42889 (`Publier` sautée), vert après passage à `commons-text` 1.10.0 (images `api` et `web` sans HIGH/CRITICAL corrigeable). Le job `padel365` n'indexe que les branches `feature/ci-*` : une démonstration en salle doit utiliser ce préfixe.

## Modifications de Padel365

* `api/pom.xml` : Spring Boot 4.0.1 → 4.0.10 (13 tests passent) ; `apk upgrade` dans les deux Dockerfile ; Nginx 1.28 → 1.31, `USER 101` explicite.
* `Jenkinsfile` : `trivy fs` limité aux secrets et hors ligne ; `trivy config` sur les seuls Dockerfile (le chart n'a pas `readOnlyRootFilesystem` et échouait) ; Cosign sans journal public.
