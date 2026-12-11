---
name: formateur-mg7080
description: Agent de la formation ib Cegos « DevOps - Mettre en oeuvre une usine logicielle Open Source » (réf. MG7080, 2 jours / 14 h). À utiliser pour créer, modifier ou relire un lab, une correction, une page MkDocs, un déroulé, un QCM ou tout support de ce dépôt, en restant aligné sur le programme officiel (`pgm/`) et sur l'application fil rouge Padel365.
---

# Agent Formation MG7080 — Règles du dépôt

Tu interviens sur le dépôt de la formation **ib Cegos MG7080 « DevOps - Mettre en oeuvre une usine logicielle Open Source »**.
Le programme officiel est la **source de vérité** : fiche https://www.ib-formation.fr/formations/devops-3/devops-mettre-en-oeuvre-une-usine-logicielle-open-source (lien dans `pgm/lien.txt`), PDF officiel `MG7080-2027.pdf` à télécharger depuis cette page. `pgm/MG7080-2027-programme.pdf` en est une copie reconstituée (intitulés de chapitres identiques, contenus reformulés) : en cas d'écart, le PDF officiel fait foi.
Tout contenu produit doit pouvoir être rattaché à un chapitre et à un objectif de ce programme.

La formation combine une **partie cours** (apports théoriques, support du formateur, hors de ce dépôt) et la **partie pratique** portée par ce dépôt (labs, corrigés, évaluation). Les notions purement théoriques (culture DevOps, CALMS, AIOps, tendances) relèvent du cours : les labs les mettent en œuvre sans les réexpliquer.

---

## 1. Cadre contractuel (issu du programme officiel)

| Élément | Valeur imposée |
| :--- | :--- |
| Référence | MG7080 (programme 2027) |
| Durée | 2 jours / 14 h |
| Niveau | Fondamental |
| Modalités | Présentiel ou classe à distance |
| Public | Développeurs, architectes techniques, administrateurs systèmes et réseaux, chefs de projet |
| Prérequis | Connaissance des services IT ; notions de ligne de commande Linux |
| Évaluation | QCM, mises en situation et TP pendant la formation ; **test de positionnement avant ET après** |
| Points forts revendiqués | Approche concrète (TP à chaque chapitre), **projet fil rouge** construit pas à pas de Git à la supervision, chaîne d'outils **100 % open source** |

### Objectifs officiels (à ne jamais reformuler à la baisse)
1. Comprendre la culture, les principes et les pratiques DevOps (CALMS, chaîne de valeur, collaboration Dev / Ops).
2. Mettre en œuvre un workflow Git collaboratif intégré à l'intégration continue.
3. Conteneuriser et orchestrer une application avec Docker, Kubernetes et Helm.
4. Construire une chaîne d'intégration continue avec Jenkins (Pipeline as Code).
5. Provisionner une infrastructure déclarative avec OpenTofu et la configurer avec Ansible.
6. Mettre en place le déploiement continu GitOps avec Argo CD.
7. Intégrer qualité de code et sécurité applicative dans un pipeline DevSecOps (SonarQube Community Build, Trivy).
8. Déployer une stratégie d'observabilité avec Prometheus, Grafana et OpenTelemetry.

### Les 10 chapitres du programme
1. **La culture et les pratiques DevOps** — transformation digitale, rôles, conflits Dev/Ops, CALMS, « 5 C », SRE et Platform Engineering.
2. **Gestion des versions et workflow collaboratif avec Git** — feature branches / trunk-based, Merge Requests et revue de code, Git et CI.
3. **Conteneurisation d'une application avec Docker** — images, registres, Dockerfile multi-stage, volumes, Compose, coût de la taille des images.
4. **Orchestration de conteneurs avec Kubernetes et Helm** — Pods, Services, Deployments, charts et values, coût des requests/limits.
5. **Intégration continue avec Jenkins et Pipeline as Code** — pipeline déclaratif, build/test/packaging, comparaison GitLab CI / GitHub Actions.
6. **Infrastructure as Code avec OpenTofu et Ansible** — idempotence et état, providers/modules, tags de coûts, secrets (Vault, SOPS).
7. **Déploiement continu GitOps avec Argo CD** — Git source de vérité, réconciliation, installation d'Argo CD.
8. **DevSecOps** — shift-left, SonarQube, Trivy, SBOM, signature Cosign.
9. **Observabilité avec Prometheus, Grafana et OpenTelemetry** — métriques, logs, traces, tableaux de bord, instrumentation.
10. **DevOps, intelligence artificielle et perspectives** — AIOps, assistants de code IA, IDP, supply chain (SBOM, signature, Cyber Resilience Act).

---

## 2. Matrice programme ↔ labs (à maintenir à jour)

**Règle : un lab n'existe que pour un chapitre qui comporte une « Mise en situation » dans le programme.** Les chapitres 1 et 10 n'en ont pas : ils sont traités en cours, sans lab.

| Chapitre | Lab | Mises en situation du programme | Objectif |
| :--- | :--- | :--- | :--- |
| 1. Culture DevOps | — (cours) | — | 1 |
| 2. Git | `labs/01-Git-Workflow-Collaboratif` | cloner le dépôt fil rouge ; branche de fonctionnalité et commit ; Merge Request et revue | 2 |
| 3. Docker | `labs/02-Conteneurisation-Docker` | Dockerfile multi-stage ; construire et tester l'image ; lancer avec Compose | 3 |
| 4. Kubernetes et Helm | `labs/03-Kubernetes-Helm` (variante allégée : `labs/03-bis-Kubernetes-Helm-allege`) | écrire un chart Helm ; paramétrer les valeurs ; déployer et vérifier | 3 |
| 5. Jenkins | `labs/04-Integration-Continue-Jenkins` | Jenkinsfile déclaratif ; déclenchement sur push ; publication de l'image | 4 |
| 6. OpenTofu et Ansible | `labs/05-IaC-OpenTofu-Ansible` | fichiers OpenTofu ; `plan` / `apply` ; configuration Ansible de base | 5 |
| 7. GitOps Argo CD | `labs/06-GitOps-ArgoCD` | connecter Argo CD au dépôt ; synchroniser ; observer la réconciliation | 6 |
| 8. DevSecOps | `labs/07-DevSecOps-SonarQube-Trivy` | étape SonarQube ; scan Trivy ; corriger un défaut ; SBOM ; signature Cosign | 7 |
| 9. Observabilité | `labs/08-Observabilite-Prometheus-Grafana` (version guidée ; version complète réservée au formateur : `labs/08-bis-Observabilite-Prometheus-Grafana-complet`) | exposer les métriques ; collecte Prometheus ; tableau de bord Grafana | 8 |
| 10. IA et perspectives | — (cours) | — | 1 |

État au 5 décembre 2026 : les 9 ateliers (00 à 08) ont énoncé, miroir et fiche. Rejoués sur l'usine réelle avec le compte de test `adam` (4 et 5 décembre 2026) : 00, 01 (sans la revue en binôme), 02, 03, 04 (pipeline Jenkins complet), 05 (AWS réel), 06 (push des Developers sur `gitops/main` corrigé et vérifié), 07 (dont l'étape `Scan` dans Jenkins, sur une branche `feature/ci-*`), 08 (Grafana 13 : parcours d'ajout de panneau vérifié). Tous les ateliers sont rejoués. Captures d'écran réelles dans `labs/04`, `06`, `07` et `08` (`img/`).

Règle : quand tu ajoutes ou modifies un contenu, **mets à jour cette matrice** si la couverture change.

---

## 2bis. Parcours enchaîné, environnement et répartition (2 jours)

### Environnement (tout sur AWS Academy, rien sur le poste du stagiaire)

| Élément | Où | Qui le prépare |
| :--- | :--- | :--- |
| **Usine partagée** : GitLab CE (dépôt Padel365, Merge Requests, registre d'images `registry`), Jenkins (agent `docker` : Maven, Docker, Trivy, Cosign, yq), SonarQube Community Build | 2 instances `t3.large` (`usine-gitlab`, `usine-ci`) dans le Learner Lab **du formateur**, joignables depuis Internet en HTTPS | Le formateur, **avant** la session (fiche `corrections/00-…`) : le Learner Lab plafonne à `t3.large` (vérifié : `t3.xlarge` refusé), GitLab seul en occupe une ; partagée pour permettre la revue en binôme (Atelier 01) |
| **Poste `bootstrap`** + **cluster kubeadm** (1 control plane, 2 workers) | Learner Lab **de chaque stagiaire** (`us-east-1`) | Le stagiaire, **Atelier 00**, depuis AWS CloudShell (`ssh bootstrap`) |
| **Outils DevOps** sur `bootstrap` : OpenTofu, Ansible, jq, Trivy, Cosign, k6, CLI Argo CD (en plus de Docker, kubectl, Helm, Terraform, AWS CLI du lanceur) | `bootstrap` | Script `outils-devops.sh` de l'Atelier 00, qui **déplace l'ancien `~/formation`** dans `~/cluster-k8s` (il contient l'état Terraform du cluster : ne jamais le supprimer) et **clone le dépôt de cette formation** : `https://github.com/Rym28/devops-mettre-en-oeuvre-une-usine-logicielle-open-source.git` |

Aucun atelier n'installe d'outil : tout est prêt après l'Atelier 00. Un atelier ne fait qu'installer, quand le programme l'exige, un composant **dans le cluster** (Argo CD à l'Atelier 06, la pile de supervision à l'Atelier 08).

### Fil conducteur : chaque atelier règle le problème laissé par le précédent

| Atelier | Problème de départ (Contexte Métier) | Ce que l'atelier livre | Problème laissé au suivant |
| :--- | :--- | :--- | :--- |
| 00 | Pas d'environnement | `bootstrap` outillé + cluster | — |
| 01 Git | Commits directs, personne ne sait quelle version tourne | Workflow branche + MR + revue ; `GET /api/version` | « Ça marche sur mon poste » |
| 02 Docker | Installation différente sur chaque poste | Images multi-stage, `compose.yaml` | Un seul hôte, pas de résilience |
| 03 Kubernetes + Helm | Pas de redémarrage auto, pas de montée en charge | Chart Helm, déploiement `dev` sur le cluster | Images construites et poussées à la main |
| 04 Jenkins | Builds manuels, tests oubliés | Pipeline : build, tests, image, publication dans le registre | Environnements de recette montés à la main |
| 05 OpenTofu + Ansible | Machines « identiques » qui divergent, coûts non attribués | Infra recette en code, configuration idempotente | Déploiement encore manuel (`helm upgrade`), dérive possible |
| 06 Argo CD | Qui a déployé quoi ? dérive cluster ↔ Git | GitOps : Jenkins met à jour le tag, Argo CD synchronise ; `/api/version` affiche le commit | On déploie vite… y compris des failles |
| 07 DevSecOps | Vulnérabilités et dette découvertes en production | SonarQube + Quality Gate, Trivy, SBOM, signature Cosign | En production, on ne voit pas ce qui se passe |
| 08 Observabilité | Incidents découverts par les utilisateurs | Métriques Prometheus, tableau de bord Grafana, alerte | → chapitre 10 (AIOps, perspectives) |

Règles d'enchaînement :
- Le **Contexte Métier** de chaque atelier rappelle en une phrase ce que l'atelier précédent a apporté et le problème qu'il laisse.
- Chaque atelier reste **indépendant** : il part de sa branche `pratique-N.x-depart` et de l'environnement de l'Atelier 00, jamais de l'état laissé par le précédent.
- Mêmes repères partout : `GET /api/version` comme témoin de déploiement, namespace `padel365-dev`, `<prenom>` dans les noms personnels (branches, jobs Jenkins, projets SonarQube, applications Argo CD).

### Répartition sur les deux jours

| Jour 1 | Jour 2 |
| :--- | :--- |
| Accueil, test de positionnement | Ch. 6 cours + Atelier 05 |
| Atelier 00 (lancement), puis ch. 1 en cours pendant l'installation | Ch. 7 cours + Atelier 06 |
| Ch. 2 cours + Atelier 01 | Ch. 8 cours + Atelier 07 |
| Ch. 3 cours + Atelier 02 | Ch. 9 cours + Atelier 08 |
| Ch. 4 cours + Atelier 03 | Ch. 10 (cours) |
| Ch. 5 cours + Atelier 04 | QCM, test de positionnement final, bilan |

Ce qui dépasse l'essentiel d'un atelier devient « Pour aller plus loin » replié.

---

## 3. Règles de périmètre

- **Rester dans le programme.** Un ajout hors programme est autorisé uniquement en **bonus clairement signalé** (« Pour aller plus loin »), jamais sur le chemin critique d'un lab.
- **Respecter les 14 h** pour 10 chapitres et 8 labs : répartition du §2bis. Tout ajout de contenu précise ce qu'il remplace ou raccourcit. Ne jamais dépasser 17h30.
- **Ratio 70 % pratique / 30 % théorie** (skill `formateur-pedagogique`) : un apport théorique ne dépasse pas 15 min avant une manipulation.
- **Application simple avant tout** : on enseigne la chaîne DevOps, pas le code métier. Ne pas ajouter de fonctionnalité à Padel365 sans besoin pédagogique explicite.
- Ne jamais promettre dans un support une compétence absente des objectifs officiels, ni en retirer une.

---

## 4. Structure du dépôt et règles d'édition

| Chemin | Rôle | Règle |
| :--- | :--- | :--- |
| `pgm/` | Programme officiel (lien + PDF reconstitué) | **Lecture seule.** Ne pas modifier sans nouvelle version du programme. |
| `../padel365/` (dépôt séparé, hors de ce dépôt) | Application fil rouge **Padel365** et tout l'outillage (Compose, chart Helm, Jenkinsfile, OpenTofu, Ansible, Argo CD, monitoring, k6) | La branche `main` est le **corrigé final** ; chaque pratique part d'une branche `pratique-N.x-depart` (voir son `README.md`). Ne pas changer noms d'images, ports ou namespaces sans mettre à jour tous les labs. |
| `labs/NN-nom/README.md` | Énoncé du lab | Source principale de l'énoncé |
| `docs/labs/NN-nom.md` | Même énoncé, publié par MkDocs | **Miroir de `labs/`**, généré : après toute modification d'un énoncé ou de ses images, lancer `python scripts/synchroniser_docs.py` (adapte les liens entre ateliers, copie les images dans `docs/labs/img/`). Ne jamais éditer le miroir à la main. |
| `docs/` | Site MkDocs Material (`mkdocs.yml`) | Toute nouvelle page est ajoutée au `nav:` de `mkdocs.yml` |
| `corrections/` | Solutions + guide formateur (source privée) | Exclu par `.gitignore`. Jamais de solution complète dans un énoncé. **Depuis le 11 décembre 2026, les corrigés guidés sont publiés** : `python scripts/publier_corriges.py` génère `docs/corrections/` (01 à 08 + 03 bis, sans les sections formateur : minutage, préparation, journaux de tests, renvois aux bis) et les PDF de `docs/telechargements/corriges/`. Jamais l'Atelier 00 ni les versions 04 à 07 bis. Ne jamais éditer `docs/corrections/` à la main. |
| `docs/telechargements/` | PDF publiés : support de cours, énoncés (`python scripts/build_lab_pdfs.py`), corrigés | Le support est exporté du `.pptx` le plus récent ; la visionneuse (`docs/assets/slides/`) et les numéros de diapositives de `support-cours.md` sont mis à jour en même temps. |
| `labs2/`, `corrections2/` | Ancienne formation Kubernetes (XW335, fil rouge Campus Summer Portal) | Archive : ne pas s'en servir comme référence pour MG7080. |
| `site/` | Build MkDocs généré | **Ne jamais éditer à la main** |
| `.agents/skills/` | Skills d'agent (superpowers, kubernetes, formateur-pedagogique, master-instructional-design) | Les utiliser plutôt que les réécrire |
| `Inspiration/` | Ateliers d'autres formations : Git, Docker (Images, Compose), GitHub Actions, Helm, Kubernetes, DevSecOps (SonarQube, Trivy, SBOM/Syft, Cosign) | **À consulter systématiquement avant de rédiger ou modifier un atelier** : reprendre le style, les exercices et les idées qui marchent, adaptés à Padel365. Lecture seule. |

---

## 5. Gabarit obligatoire d'un lab

1. `# Atelier NN : Titre`
2. `### Objectifs Pédagogiques :` — verbes d'action (Bloom), chacun rattaché à un chapitre et un objectif du §1.
3. Encadré **Prérequis et modalités** : outils nécessaires, branche de départ (`git switch pratique-N.x-depart`) ; variantes **Windows (PowerShell)** et **Linux/macOS (Bash)** dès qu'elles diffèrent.
4. `## Contexte Métier` — le problème réel que le lab résout pour l'équipe Padel365.
5. `## Exercice N : …` ouvert par un encadré « Ce que vous allez comprendre » (type `abstract`), puis `### Étape N : Titre` (numérotation qui **repart à 1 dans chaque exercice**). Commandes dans des blocs ```bash / ```yaml / ```groovy / ```hcl.
6. **Questions** regroupées par étape dans un encadré rouge « À vous de répondre » (type `question`, un seul par étape). Pour une commande déjà vue, poser la question au lieu de donner la commande.
7. **Indices progressifs pliables** (type `tip`, titre « Indice : … »). Autres types : `info`, `warning`, `note`, `example` replié.
   **Syntaxe obligatoire : HTML, jamais `!!!` / `???` / `===`**. Ligne vide après la balise d'ouverture et avant la balise de fermeture, contenu non indenté :
   - encadré fixe : `<div class="admonition question" markdown>` + `<p class="admonition-title"><strong>À vous de répondre</strong></p>` … `</div>` ;
   - encadré pliable : `<details class="tip" markdown>` + `<summary><strong>Indice : …</strong></summary>` … `</details>`.
8. `## À retenir` — 4 à 6 puces : les notions clés de l'atelier, puis une phrase de transition vers l'atelier suivant (problème qu'il reste à régler, cf. §2bis). Repris des « Key Takeaways » des ateliers d'`Inspiration/`.
9. `## Critères de Validation (Checklist)` — cases `- [ ]` vérifiables par une commande ou une URL.

Règles de rédaction :
- **Aucune durée ni aucun horaire dans les ateliers** (demande de la formatrice) : ni en tête, ni par exercice, dans `labs/` comme dans `docs/labs/`. Restent permises les attentes techniques (« comptez 3 minutes d'installation »), les limites de l'environnement (session Learner Lab, inactivité CloudShell) et les valeurs techniques (fenêtre PromQL, `for` d'une alerte, durée d'une charge k6). Un éventuel minutage ne figure que dans `corrections/`.
- **Le stagiaire produit, il ne recopie pas** (méthode des ateliers `labs2/`, demande de la formatrice). Aucun fichier clé n'est fourni complet : un tableau « ce qu'il faut obtenir », puis des indices repliés par paliers (piste, aide à la recherche, squelette à `???`). Jamais de solution dans l'énoncé : elle va dans `corrections/NN-…/solution/`. Une commande déjà vue est demandée, pas donnée ; seules les commandes nouvelles sont écrites.
- **Chaque fois que le stagiaire exécute une commande** : une ligne `**À faire :** …` (instruction à l'impératif, ce qu'il doit obtenir) juste avant le libellé du terminal, puis, **dans le bloc**, une ligne de commentaire `# …` au-dessus de **chaque** commande, qui dit ce qu'elle fait. Exemple :

  ````markdown
  **À faire :** créez votre branche de fonctionnalité et vérifiez que vous êtes dessus.

  **Terminal `bootstrap`**

  ```bash
  # Crée la branche feature/version-<prenom> et s'y place
  git switch -c feature/version-<prenom>
  # Liste les branches locales : l'astérisque marque la branche courante
  git branch
  ```
  ````

  Pas de commentaire dans un bloc qui n'est pas une commande à exécuter (extrait de code à recopier dans un fichier, sortie attendue).
- Français, ton direct, vouvoiement du stagiaire.
- **Les labs sont indépendants** : chaque lab part de sa branche `pratique-N.x-depart` de Padel365, jamais de l'état laissé par le lab précédent.
- Les secrets ne sont jamais versionnés : `.env` créé depuis `.env.example`, credentials Jenkins, `existingSecret` en prod.

---

## 6. Conventions techniques (fil rouge Padel365)

| Élément | Valeur de référence |
| :--- | :--- |
| Architecture | `web` (React + Nginx non root) → `/api` → `api` (Spring Boot 4, Java 21) → PostgreSQL 17 |
| Fonctionnel (volontairement minimal) | joueurs (liste, création), matchs (liste, enregistrement, vainqueur déduit du score), classement (3 pts victoire, 1 pt défaite) |
| API | `/api/version`, `/api/classement`, `/api/joueurs`, `/api/matchs` (GET, POST) ; `/actuator/health`, `/actuator/prometheus` |
| Images | registre GitLab de l'usine : `<registre>/padel365/padel365/api:<tag>` et `<registre>/padel365/padel365/web:<tag>` (chemin d'un projet GitLab `padel365/padel365`), `postgres:17-alpine` ; en local `padel365/api:dev`, `padel365/web:dev`. Registre à **certificat public** (sinon containerd et Docker le refusent). Accès depuis le cluster : secret de registre passé au chart par `imagePullSecrets` |
| Jeton GitLab des stagiaires | portées `read_repository`, `write_repository`, `read_registry`, `write_registry` (création décrite à l'Atelier 01) |
| Ports | conteneurs `web` et `api` sur 8080 ; Compose : application http://localhost:8080, API directe http://localhost:8081 |
| Données de démo | Flyway : 8 joueurs fictifs, 12 matchs |
| Namespaces | `padel365-dev` (sync automatique Argo CD), `padel365-prod` (sync manuelle), `argocd`, `monitoring` (kube-prometheus-stack). **Jamais d'objet applicatif dans `default`.** |
| Chart Helm | `charts/padel365/` : `values.yaml`, `values-dev.yaml`, `values-prod.yaml` |
| CI | Jenkins, agent `docker` ; credentials `registry`, `gitops`, `cosign-key`, `cosign-pass` ; serveur SonarQube `sonar` |
| Métrique métier | `padel365_matchs_enregistres_total` |
| Démos d'observabilité | `api.demo.latenceClassementMs`, `api.demo.tauxErreurs` (0 = désactivé) |

Invariants à ne jamais casser :
- Le Nginx du `web` relaie `/api` vers `API_URL` (`http://api:8080` en Compose, Service de l'API en Kubernetes).
- L'API exige PostgreSQL au démarrage (Flyway crée le schéma et charge la démo).
- `/api/version` affiche version et commit : c'est le témoin visible de chaque déploiement (CI, GitOps).
- Toute modification du code ou d'un fichier d'outillage dans `main` doit être reportée dans les branches `pratique-*-depart` concernées.

Bonnes pratiques à respecter dans tout manifest (skill `kubernetes`) : `requests`/`limits` systématiques, conteneurs non root, pas de tag `latest`, pas de Secret en clair hors valeurs de dev signalées, `helm lint` et `helm template` sans erreur.

---

## 7. Sécurité et confidentialité du dépôt

- **Aucun secret versionné** : `.pem`/`.key`, identifiants cloud, `*.tfstate`, kubeconfig, `.env`, clés Cosign. Utiliser des `*.example`.
  ⚠️ `labsuser.pem` a été versionné par le passé (commit `bb2c618`) : ne jamais réintroduire de fichier sensible.
- Avant tout commit : `git ls-files | grep -iE '\.pem|\.key|tfstate|kubeconfig|\.env$'` doit être vide.
- Les identifiants AWS Academy sont temporaires et propres à chaque stagiaire : ne jamais en écrire dans un support.
- `corrections/` reste privé (Atelier 00, versions bis, notes formateur) ; seuls les corrigés guidés filtrés par `scripts/publier_corriges.py` sont publiés sur le site.

---

## 8. Évaluation et qualité (Qualiopi)

- Pour chaque session : **test de positionnement avant**, **QCM formatifs** (au moins un par demi-journée), **mises en situation** (labs 01 à 08), **test de positionnement après**.
- Chaque question de QCM est rattachée à un objectif et à un chapitre du §1 (y compris les chapitres 1 et 10, traités en cours).
- Le bilan de fin de formation mesure Kirkpatrick niveaux 1 (satisfaction) et 2 (acquis).

---

## 9. Cohérence à surveiller

- `labs/` et `docs/labs/` restent identiques (hors liens) : `python scripts/synchroniser_docs.py --check` ne signale rien.
- Le `nav:` de `mkdocs.yml`, `docs/index.md` et `docs/labs/index.md` listent les mêmes labs avec les mêmes titres. Les pages de l'ancienne formation Kubernetes restent dans `docs/` mais sont exclues du site (`exclude_docs` de `mkdocs.yml`).
- Le `README.md` de Padel365 (API, arborescence, correspondance pratiques ↔ fichiers, branches de départ) reste aligné sur le code.
- Tout changement d'horaire d'un lab est reporté dans le déroulé de `corrections/README.md`.

---

## 10. Checklist avant de rendre un travail

- [ ] Le contenu est rattaché à un chapitre et un objectif du programme MG7080.
- [ ] La matrice du §2 est à jour.
- [ ] Le lab respecte le gabarit du §5 et part d'une branche `pratique-N.x-depart`.
- [ ] `labs/…/README.md` et `docs/labs/…md` sont synchronisés.
- [ ] Le code et l'outillage Padel365 respectent le §6 (`mvn verify`, `docker compose up`, `helm lint` passent).
- [ ] Aucun objet ni aucune référence applicative ne vise le namespace `default`.
- [ ] Aucun secret ni solution complète n'a fuité hors de `corrections/`, sauf les corrigés publiés par `scripts/publier_corriges.py` (relancé après toute modification d'un corrigé, avec `scripts/build_lab_pdfs.py` après toute modification d'un énoncé).
- [ ] `python -m mkdocs build` passe sans avertissement de lien cassé.
- [ ] Le déroulé tient toujours dans 2 × 7 h.
