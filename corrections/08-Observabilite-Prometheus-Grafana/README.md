# Corrigé formateur — Atelier 08 : Observabilité avec Prometheus et Grafana

> Confidentiel : à diffuser uniquement en fin d'atelier. Chapitre 9 du programme MG7080, objectif 8. Durée : 35 min. Version **guidée** : les trois mises en situation du programme (exposer les métriques, configurer leur collecte, construire un tableau de bord) avec les commandes et le `ServiceMonitor` donnés. La version complète (lecture du code, `ServiceMonitor` à écrire, deux terminaux) est l'[Atelier 08 bis](../08-bis-Observabilite-Prometheus-Grafana-complet/README.md).

## Quand choisir 08 plutôt que 08 bis

| Groupe | Atelier |
| :--- | :--- |
| cas général, non-développeurs, fin de deuxième journée | **08** : un seul terminal, adresses calculées, `ServiceMonitor` donné, 6 questions |
| groupe à l'aise, temps disponible | **[08 bis](../08-bis-Observabilite-Prometheus-Grafana-complet/README.md)** : lecture du code, `ServiceMonitor` écrit à partir d'un tableau, deux terminaux, 13 questions, panneau bonus |

**En résumé :** 08 garde les trois mises en situation ; ce qu'il retire, c'est la recherche et la lecture, pas les notions.

| Retiré ou simplifié par rapport à l'atelier 08 bis | Comment |
| :--- | :--- |
| Lecture commentée de `application.yaml`, `MatchService.java`, `pom.xml` | Un paragraphe ; 2 questions au lieu de 5 |
| Ajout de la dépendance avec `micro` | Une commande `sed` donnée, vérifiée par `grep` |
| Relevé des deux adresses de `k8s-control` (`kubectl get nodes -o wide`, console EC2) | Calculées à l'étape 0 : `kubectl … jsonpath` (interne) et `terraform output` (Elastic IP publique, état Terraform de l'Atelier 00 sur `bootstrap`) |
| `ServiceMonitor` à écrire (tableau, 3 indices, squelette, annexe) | Donné par `cat > … <<'EOF'`, expliqué par un tableau |
| Deuxième terminal pour `k6`, chronologie, tableau des rôles | `k6` en arrière-plan dans le même terminal ; 3 matchs par une boucle |
| 4 captures pour l'enregistrement du panneau, panneau bonus | Une ligne « Save, Save, Back, Exit edit » ; bonus retiré |

**En résumé :** environ 400 lignes au lieu de 889 ; aucune préparation supplémentaire (même branche `pratique-9.1-depart`, mêmes images, même pile).

* Les deux ateliers ne se cumulent pas : faire l'un **ou** l'autre (même release, même namespace, mêmes NodePorts).

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 5 min | Étape 0 : pile de supervision, clone, variables, deux adresses affichées |
| 7 min | Exercice 1 : dépendance (`sed`), construction (1 min environ) et publication |
| 13 min | Exercice 2 : déploiement, `ServiceMonitor`, cible **up**, `k6` en arrière-plan, compteur à 3 |
| 8 min | Exercice 3 : import du tableau RED, panneau personnel |
| 2 min | Nettoyage, « À retenir », transition vers le chapitre 10 |

## Corrigé, exercice par exercice

### Étape 0 : préparer l'environnement

Blocs de l'énoncé tels quels. Les deux dernières lignes affichent `Prometheus : http://<IP>:30090    Grafana : http://<IP>:30300`.

**Si ça bloque :** `IP_PUBLIQUE` vide → `bootstrap` reconstruit sans l'état Terraform de l'Atelier 00 : relever l'adresse publique de `k8s-control` dans la console EC2 (Elastic IP `k8s-control-eip`). `NOEUD` vide → `kubectl get nodes` ne répond pas : refaire l'Atelier 00, étape kubeconfig.

### Exercice 1 : exposer les métriques

Le `grep` affiche le bloc `<dependency>` de `micrometer-registry-prometheus` juste avant `</dependencies>` ; `docker push` se termine par `digest: sha256:…`.

1. L'**activité** de l'application : c'est une métrique **métier**, déclarée dans le code par l'équipe (`Counter.builder` dans `MatchService`), à côté des métriques **techniques** fournies par Spring Boot (`http_server_requests_…`, `jvm_…`).
2. `padel365_matchs_enregistres_total`.

**Si ça bloque :** `unauthorized` / `denied` → le jeton n'a pas `write_registry`. Le `grep` n'affiche rien → `sed` lancé hors de `~/padel365` (`cd ~/padel365`, puis relancer).

### Exercice 2 : configurer la collecte

Attendus : `deployment "padel365-api" successfully rolled out` ; `servicemonitor.monitoring.coreos.com/padel365-api created` ; dans `/targets`, `serviceMonitor/padel365-dev/padel365-api/0` **`1 / 1 up`** en moins d'une minute ; trois réponses `{"id":…}` ; `padel365_matchs_enregistres_total` → **3** (la charge `samedi-soir.js` ne fait que des `GET`).

1. **Sans l'étiquette `release`**, Prometheus ignore le `ServiceMonitor` : la pile ne retient que ceux qui portent `release: kube-prometheus-stack`. **Aucune erreur** : `kubectl apply` réussit, mais la cible n'apparaît jamais. Preuve à montrer : `kubectl -n monitoring get prometheus kube-prometheus-stack-prometheus -o jsonpath='{.spec.serviceMonitorSelector}'` → `{"matchLabels":{"release":"kube-prometheus-stack"}}`.
2. **Non** : un compteur ne fait que monter. Il repart à 0 seulement si le pod redémarre ; d'où `increase` à l'exercice 3.

**Si ça bloque :** `ImagePullBackOff` → indice de l'énoncé. Cible `DOWN` en `404` → image sans la dépendance : nouveau tag, `docker build`, `docker push`, `helm upgrade`. Valeur inférieure à 3 → attendre la collecte suivante (15 s).

### Exercice 3 : construire le tableau de bord

Tableau **Padel365 · RED** chargé en 10 à 20 s ; requête du panneau → environ 3 (`increase` extrapole aux bords de la fenêtre : 3,26 à 3,45 lors du rejeu, d'où les décimales).

1. **R** : « Rate : requêtes par seconde » ; **E** : « Errors : taux de réponses 5xx » ; **D** : « Duration : latence p95 ». Mémoire et CPU sont des indicateurs de **saturation**.
2. **Exporter** le JSON du tableau (menu *Export*) et le **versionner** dans `monitoring/` par une Merge Request : la ConfigMap le recharge à chaque installation.

**Panneau Errors à « No data » :** normal tant qu'il n'y a aucune réponse 5xx (la requête divise une série vide). Le dire avant que la question vienne.

## Points de vigilance

* **`pkill -x k6`** au nettoyage : `kill %1` viserait la première tâche du terminal, pas forcément `k6`. Ne pas proposer `pkill -f samedi-soir.js` : lancé par `ssh bootstrap '…'`, il tue la session SSH elle-même (vérifié).
* **`allowUiUpdates=true`** (étape 0) : sans lui, l'enregistrement du panneau est refusé (`Cannot save provisioned dashboard`) : relancer la commande `helm upgrade --install kube-prometheus-stack …`.
* **Variable `Namespace` du tableau RED** vide tant que Prometheus n'a collecté aucune requête : la charge `k6` est lancée avant l'import, c'est voulu.
* **Clone déjà présent** (Ateliers 05 à 07) : `git clone` répond `already exists`, et `git switch` peut refuser à cause de fichiers modifiés : `git stash`, puis `git switch pratique-9.1-depart`.

## Testé

**Rejoué sur l'usine réelle le 11 décembre 2026** (compte `testeur`, branche `pratique-9.1-depart`, cluster kubeadm 1.30 de `bootstrap`) : blocs extraits de l'énoncé et exécutés tels quels (seules substitutions : `<prenom>` = `testeur08bis`, `<identifiant>` = `testeur`, jeton lu dans un fichier au lieu de `read -s`). `helm upgrade` de la pile OK ; `git clone` → `already exists` puis `git switch` OK ; `NOEUD` = `172.31.43.68`, `IP_PUBLIQUE` = Elastic IP de `k8s-control` ; Prometheus (`/-/ready`) et Grafana (`/login`) joignables en HTTP 200 sur l'adresse publique ; `sed` : bloc ajouté une seule fois ; image `metriques-testeur08bis` (tag du test) construite et publiée (58 s sans cache, rejeu de la version complète, aujourd'hui 08 bis, le même jour) ; `padel365-api` *successfully rolled out* ; cible **up** en moins d'une minute ; 3 matchs ; `padel365_matchs_enregistres_total` → **3** ; tableau chargé (HTTP 200) ; `sum(increase(…[5m]))` → 3,26 ; nettoyage OK. `k6` (version complète, même jour) : 100 % de `checks`, 13 173 requêtes, p95 18 ms. Le parcours cliqué de Grafana est celui de la version complète (aujourd'hui 08 bis), vérifié le 7 décembre 2026 ; non recliqué ce jour-là.
