# Corrigé formateur — Atelier 03 : Kubernetes et Helm

> Confidentiel : à diffuser uniquement en fin d'atelier. Chapitre 4 du programme MG7080, objectif 3. Durée : 1 h.

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 5 min | Étape 0 : `ssh bootstrap`, clone, branche de départ |
| 10 min | Exercice 1 : lecture de `k8s/` et du chart |
| 12 min | Exercice 2 : les trois `???`, `helm lint`, `helm template` |
| 8 min | Exercice 3 : `~/mes-valeurs.yaml`, vérification de la fusion |
| 22 min | Exercice 4 : installation (2 min d'attente), version, self-healing, livraison défectueuse, rollback, coût, désinstallation |
| 3 min | « À retenir » et transition vers l'Atelier 04 |

## Ce que le stagiaire doit trouver

Le stagiaire écrit lui-même ; aider en renvoyant à l'indice suivant, jamais à la solution.

* **Branche de départ** : `templates/api-deployment.yaml` est remplacé par [depart/api-deployment.yaml](depart/api-deployment.yaml) (8 trous, au lieu de 3).
* Solutions : [solution/](solution/).
* Commandes : `helm template padel365 . -f values-dev.yaml -f ~/mes-valeurs.yaml` ; `helm upgrade --install padel365 . -n padel365-dev --create-namespace -f values-dev.yaml -f ~/mes-valeurs.yaml` ; `kubectl get pods -n padel365-dev --watch` ; `helm history padel365 -n padel365-dev` ; `helm rollback padel365 1 -n padel365-dev`.

## Préparation (avant la session)

1. **Images dans le registre de l'usine.** Le pipeline de l'Atelier 04 n'a pas encore tourné : publiez vous-même `api` et `web` en `1.4.0` dans le registre GitLab de l'usine, sous `<REGISTRE>/padel365/padel365/api` et `<REGISTRE>/padel365/padel365/web` (`docker build` puis `docker push` depuis `api/` et `web/` de la branche `main`). Communiquez l'adresse `<REGISTRE>` aux stagiaires.
2. **Accès au registre :** le projet `padel365/padel365` de l'usine est **privé** (vérifié le 4 décembre 2026 : téléchargement anonyme refusé, `access forbidden`). L'énoncé fait donc créer à chaque stagiaire le secret `gitlab-registry` (exercice 3, étape 2) **avant** l'installation, et `~/mes-valeurs.yaml` le cite par `imagePullSecrets`. Créé après coup, il fausse la numérotation des révisions et le retour à la révision 1 (sans secret) ne marche que grâce aux images déjà présentes sur les nœuds.
3. **Branche `pratique-4.2-depart`** du dépôt Padel365 (copie de travail du formateur : `c:\Traning\ib-cegos\padel365`), créée à partir de `main` : dans `charts/padel365/templates/api-deployment.yaml`, remplacer
   * `replicas: {{ .Values.api.replicas }}` par `replicas: ???`
   * `image: {{ include "padel365.image" .Values.api }}` par `image: ???`
   * la ligne `{{- toYaml .Values.api.resources | nindent 12 }}` (sous `resources:`) par `???` à la même indentation.

   `web-deployment.yaml` reste complet : c'est le modèle. Committer `chore: préparer la pratique 4.2`.
4. **Cluster de l'Atelier 00** : StorageClass `local-path` par défaut (volume de la base), NodePorts ouverts sur Internet (le Service web utilise `30365`). Vérifier que `30365` n'est pas déjà pris.

## Code attendu

```yaml
  replicas: {{ .Values.api.replicas }}
          image: {{ include "padel365.image" .Values.api }}
            {{- toYaml .Values.api.resources | nindent 12 }}
```

## Réponses attendues

**Exercice 1, étape 1**
1. `Secret`, `Service`, `StatefulSet` (base : `padel365-db`, avec un volume par `volumeClaimTemplates`), `Deployment` (API, web).
2. Par son `selector` `app: padel365-api`, qui correspond à l'étiquette des pods.
3. `startupProbe` : laisse à l'application le temps de démarrer (ici jusqu'à 3 min) et suspend les deux autres sondes tant qu'elle n'a pas réussi ; `readinessProbe` : le pod reçoit du trafic seulement s'il est prêt (base joignable) ; `livenessProbe` : une fois démarré, le kubelet redémarre le conteneur s'il ne répond plus.
4. Copier et modifier les fichiers à la main pour chaque environnement : duplication, oublis, mot de passe en clair. C'est ce que Helm évite.

**Exercice 1, étape 2**
1. 1 dans `values.yaml`, 3 dans `values-prod.yaml`.
2. `version` = version du **chart** (le paquet), `appVersion` = version de l'**application** livrée.
3. `requests` : `256Mi` réservés ; `limits` : `512Mi` au plus (au-delà, le conteneur est tué : `OOMKilled`).

**Exercice 2, étape 3**
1. Voir « Code attendu ».
2. Les 5 étiquettes communes (`app.kubernetes.io/part-of`, `instance`, `version`, `managed-by: Helm`, `helm.sh/chart`) : définies une fois dans `_helpers.tpl`, identiques sur tous les objets, elles permettent de tout sélectionner d'un coup.
3. `replicas: 1` devient `replicas: 4`.

**Exercice 3, étape 2**
1. De `values-dev.yaml` (`api.image.tag: "1.4.0"`) : `mes-valeurs.yaml` ne remplace que les clés qu'il contient.
2. `values-dev.yaml` l'emporterait sur les clés communes : `ServiceMonitor`, `PrometheusRule` et `Ingress` réapparaîtraient, et l'installation échouerait faute des CRD de Prometheus (vérifié : `values-dev.yaml` seul génère `ServiceMonitor` et `PrometheusRule`).
3. `values.yaml` est commun à tous les environnements et versionné : un réglage propre à un cluster va dans un fichier de valeurs à part.

**Exercice 4, étape 3**
1. Un pod passe `Terminating`, un nouveau apparaît en `ContainerCreating` puis `Running`. Le **ReplicaSet** recrée le pod (le Deployment, lui, gère les ReplicaSets lors des mises à jour).
2. Selon l'ordonnanceur : rien ne garantit deux nœuds différents sans règle d'anti-affinité (`podAntiAffinity`) ou de répartition (`topologySpreadConstraints`).
3. Compose : rien ne relance un conteneur arrêté sans politique `restart`, et la perte de l'hôte arrête tout.

**Exercice 4, étape 4**
1. `ErrImagePull` puis `ImagePullBackOff` ; les deux anciens pods tournent toujours ; `/api/version` répond `1.4.0`.
2. 25 % de 2 = 0,5, arrondi à **0** : aucun pod ancien n'est supprimé tant que le nouveau n'est pas prêt (`maxSurge` 25 % arrondi au supérieur = 1 pod en plus). La mauvaise livraison reste bloquée sans couper le service.
3. Helm vérifie que l'API Server **accepte** les objets ; il ne vérifie pas que les pods démarrent. D'où `--wait` / `--atomic` en pipeline.

**Exercice 4, étape 5**
1. Révision 3, qui reproduit la révision 1.
2. `kubectl get pods -n padel365-dev -l app=padel365-api -o jsonpath='{.items[*].spec.containers[0].image}'` (ou `kubectl describe`).

**Exercice 4, étape 6**
1. API 2 × 256Mi + web 32Mi + base 256Mi = **800Mi**.
2. 3 × 384Mi + 2 × 32Mi + 256Mi = **1 472Mi**.
3. L'ordonnanceur place les pods selon leurs `requests`, pas selon leur consommation réelle : un nœud « plein » de réservations n'accepte plus de pods, et il faut ajouter des nœuds payants même s'ils tournent à vide.

**Exercice 4, étape 7**
1. Tous les objets du chart, retrouvés par la release (Helm garde un manifeste par révision dans un Secret `sh.helm.release.v1.padel365.v<N>` du namespace).
2. Le **PVC** `data-padel365-db-0` : créé par le StatefulSet (`volumeClaimTemplates`), pas par Helm ; Kubernetes ne supprime pas les volumes d'un StatefulSet, pour protéger les données. `kubectl delete namespace` le supprime.

## Points de vigilance

* **`startupProbe` indispensable** (constaté au test) : sans elle, une `livenessProbe` à `initialDelaySeconds: 40` tuait l'API Spring Boot avant la fin de son démarrage sur un nœud chargé, en boucle (`connection refused`, `Killing`), et le frontend répondait `502 Bad Gateway`. Le chart (`api-deployment.yaml`) et `k8s/api.yaml` ont désormais une `startupProbe` (36 × 5 s). Si un stagiaire voit encore des redémarrages, vérifier la charge des nœuds (`kubectl top nodes` si Metrics-Server est installé).

* **`helm lint` passe avec les `???`** (vérifié) : seul `grep -c "???"` les détecte. Avec `???` sous `resources:`, l'API Server refuse ensuite le Deployment.
* **CRD absentes** : `values-dev.yaml` seul active `ServiceMonitor` et `PrometheusRule` ; sans kube-prometheus-stack (installé à l'Atelier 08), `helm install` échoue. D'où `~/mes-valeurs.yaml`.
* **`--reuse-values` puis évolution du chart** : sans objet ici (le chart ne change pas), mais à signaler si un stagiaire modifie `values.yaml` entre deux `upgrade`.
* **Désinstallation obligatoire** : l'Atelier 06 fait déployer `padel365-dev` par Argo CD ; une release Helm restante entrerait en conflit avec ses objets.

## Repris d'`Inspiration/`

* `Inspiration/Helm/` : tableau des termes Helm (chart, values, release, révision), `helm template --set` pour voir l'effet d'une valeur, questions sur `include "…labels"` et `version` / `appVersion`, livraison défectueuse par `--reuse-values --set …tag=…` suivie de `helm history` et `helm rollback`, indice `--wait` / `--atomic`, désinstallation et questions associées, marqueurs `???` dans un template.
* `Inspiration/kubernetes/` : chaîne Deployment → ReplicaSet → Pods, suppression d'un pod observée en direct dans un second terminal (`--watch`), rolling update qui préserve le service pendant une mauvaise livraison (`maxUnavailable`).
