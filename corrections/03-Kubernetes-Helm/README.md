# Corrigé formateur — Atelier 03 : Kubernetes et Helm

> Confidentiel : à diffuser uniquement en fin d'atelier. Chapitre 4 du programme MG7080, objectif 3. Durée : 1 h.

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 5 min | Étape 0 : `ssh bootstrap`, clone, branche de départ |
| 10 min | Exercice 1 : lecture de `k8s/` et du chart |
| 12 min | Exercice 2 : les cinq `???`, `helm lint`, `helm template` |
| 8 min | Exercice 3 : `~/mes-valeurs.yaml`, vérification de la fusion |
| 22 min | Exercice 4 : installation (2 min d'attente), version, self-healing, livraison défectueuse, rollback, coût, désinstallation |
| 3 min | « À retenir » et transition vers l'Atelier 04 |

## Ce que le stagiaire doit trouver

Le stagiaire écrit lui-même ; aider en renvoyant à l'indice suivant, jamais à la solution.

* **Branche de départ** : `templates/api-deployment.yaml` est remplacé par [depart/api-deployment.yaml](depart/api-deployment.yaml) (5 lignes à `???` : `replicas`, `image`, nom et numéro du port, utilisateur de la base, `resources`). Les sondes y sont déjà écrites : le stagiaire n'y touche pas.
* Solutions : [solution/](solution/).
* Données dans l'énoncé (exercice 3) : `echo $REGISTRE`, `micro ~/mes-valeurs.yaml`, un exemple de ligne `repo:` complète, et les trois `helm template … -f values-dev.yaml -f ~/mes-valeurs.yaml --show-only templates/{api-deployment,web-deployment,services}.yaml`. Le stagiaire n'écrit que le contenu de `mes-valeurs.yaml`.
* Commandes à retrouver : `helm upgrade --install`, `kubectl get pods --watch`, `helm history` et `helm rollback` (exercice 4). Détail : « Corrigé, exercice par exercice ».

## Préparation (avant la session)

1. **Images dans le registre de l'usine.** Le pipeline de l'Atelier 04 n'a pas encore tourné : publiez vous-même `api` et `web` en `1.4.0` dans le registre GitLab de l'usine, sous `<REGISTRE>/padel365/padel365/api` et `<REGISTRE>/padel365/padel365/web` (`docker build` puis `docker push` depuis `api/` et `web/` de la branche `main`). Communiquez l'adresse `<REGISTRE>` aux stagiaires.
2. **Accès au registre :** le projet `padel365/padel365` de l'usine est **privé** (vérifié le 4 décembre 2026 : téléchargement anonyme refusé, `access forbidden`). L'énoncé fait donc créer à chaque stagiaire le secret `gitlab-registry` (exercice 3, étape 2) **avant** l'installation, et `~/mes-valeurs.yaml` le cite par `imagePullSecrets`. Créé après coup, il fausse la numérotation des révisions et le retour à la révision 1 (sans secret) ne marche que grâce aux images déjà présentes sur les nœuds.
3. **Branche `pratique-4.2-depart`** du dépôt Padel365 (copie de travail du formateur : `c:\Traning\ib-cegos\padel365`), créée à partir de `main` : le chart y est **simplifié** (sans Ingress, supervision intégrée, OpenTelemetry ni base externe ; une seule sonde, `readinessProbe`), et `charts/padel365/templates/api-deployment.yaml` est remplacé par [depart/api-deployment.yaml](depart/api-deployment.yaml). Le script `~/pousser-chart-simplifie.sh` de `bootstrap` applique la simplification à toutes les branches (padel365 et gitops) ; vérifier `grep -c "???" charts/padel365/templates/api-deployment.yaml` = `5`.

   `web-deployment.yaml` reste complet : c'est le modèle. Committer `chore: préparer la pratique 4.2`.
4. **Cluster de l'Atelier 00** : StorageClass `local-path` par défaut (volume de la base), NodePorts ouverts sur Internet (le Service web utilise `30365`). Vérifier que `30365` n'est pas déjà pris.

## Corrigé, exercice par exercice

Pour chaque étape : les commandes, puis les réponses aux questions. Les lignes marquées **(à trouver)** ne sont pas dans l'énoncé : le stagiaire les construit avec les indices. Toutes les autres y sont écrites.

### Étape 0 : préparer le terminal

```bash
ssh bootstrap
kubectl get nodes
git clone "$GITLAB_URL/padel365/padel365.git" ~/padel365-k8s
cd ~/padel365-k8s
git switch pratique-4.2-depart
ls k8s charts/padel365 charts/padel365/templates
```

Les 3 nœuds sont `Ready`. Le dossier `templates` contient `NOTES.txt`, `_helpers.tpl`, `api-deployment.yaml`, `db.yaml`, `services.yaml` et `web-deployment.yaml`. Si `monitoring.yaml` ou `ingress.yaml` apparaît, le clone est antérieur à la simplification du chart : `git pull`.

### Exercice 1 : lire les objets Kubernetes

**Étape 1 : les manifestes « à la main »**

```bash
cat k8s/api.yaml
grep -n "kind:" k8s/*.yaml
```

1. `Secret`, `Service`, `StatefulSet` (base : `padel365-db`, avec un volume par `volumeClaimTemplates`), `Deployment` (API, web). Le **StatefulSet** garde les données de la base.
2. Par son `selector` `app: padel365-api`, qui correspond à l'étiquette des pods.
3. Copier et modifier les fichiers à la main pour chaque environnement : duplication, oublis, mot de passe en clair. C'est ce que Helm évite.

**Étape 2 : le chart Helm**

```bash
cd ~/padel365-k8s/charts/padel365
cat Chart.yaml
cat values.yaml
cat values-dev.yaml
grep -A2 "^api:" values-prod.yaml
```

1. 1 dans `values.yaml`, 3 dans `values-prod.yaml`.
2. `version` = version du **chart** (le paquet), `appVersion` = version de l'**application** livrée.
3. `requests` : `256Mi` réservés ; `limits` : `512Mi` au plus (au-delà, le conteneur est tué : `OOMKilled`).

### Exercice 2 : compléter le template de l'API

**Étape 1 : repérer les trous**

```bash
grep -n "???" templates/api-deployment.yaml
grep -n "{{" templates/web-deployment.yaml
```

5 lignes à `???` : `replicas`, `image`, le port (nom et numéro), `SPRING_DATASOURCE_USERNAME`, `resources`.

**Étape 2 : les compléter**

```bash
micro templates/api-deployment.yaml
```

Lignes attendues (fichier complet : [solution/api-deployment.yaml](solution/api-deployment.yaml)) :

```yaml
  replicas: {{ .Values.api.replicas }}
          image: "{{ .Values.api.image.repo }}:{{ .Values.api.image.tag }}"
            - { name: http, containerPort: 8080 }
              value: {{ .Values.db.user | quote }}
            {{- toYaml .Values.api.resources | nindent 12 }}
```

**Étape 3 : vérifier le rendu sans rien déployer**

```bash
grep -c "???" templates/api-deployment.yaml   # 0
helm lint .                                    # 1 chart(s) linted, 0 chart(s) failed
helm template padel365 . --show-only templates/api-deployment.yaml
helm template padel365 . --show-only templates/api-deployment.yaml --set api.replicas=4
```

1. Les 5 lignes ci-dessus. `quote` met la valeur entre guillemets : `"postgres"` reste une chaîne, quel que soit son contenu.
2. Les 5 étiquettes communes (`app.kubernetes.io/part-of`, `instance`, `version`, `managed-by: Helm`, `helm.sh/chart`) : définies une fois dans `_helpers.tpl`, identiques sur tous les objets, elles permettent de tout sélectionner d'un coup.
3. `replicas: 1` devient `replicas: 4`.

### Exercice 3 : paramétrer les valeurs pour votre cluster

**Étape 1 : écrire vos valeurs**

```bash
echo $REGISTRE
micro ~/mes-valeurs.yaml
```

Contenu attendu ([solution/mes-valeurs.yaml](solution/mes-valeurs.yaml)), `<REGISTRE>` remplacé par l'adresse affichée :

```yaml
imagePullSecrets:
  - name: gitlab-registry
api:
  replicas: 2
  image:
    repo: <REGISTRE>/padel365/padel365/api
web:
  image:
    repo: <REGISTRE>/padel365/padel365/web
  service:
    type: NodePort
    nodePort: 30365
```

Erreurs fréquentes : `$REGISTRE` écrit tel quel dans le YAML (non remplacé : `InvalidImageName`) ; `:1.4.0` ajouté au bout de `repo` (l'image devient `…/api:1.4.0:1.4.0`) ; `nodePort` placé sous `web` au lieu de `web.service` ; fichier créé dans le chart au lieu de `~/`.

**Étape 2 : donner au cluster l'accès au registre**

```bash
kubectl create namespace padel365-dev
read -s JETON
kubectl create secret docker-registry gitlab-registry -n padel365-dev --docker-server=$REGISTRE --docker-username=<identifiant GitLab> --docker-password="$JETON"
kubectl get secret gitlab-registry -n padel365-dev
```

1. Un Secret n'est utilisable que par les pods de **son** namespace : les pods de Padel365 tournent dans `padel365-dev`.
2. `docker login` range les identifiants sur `bootstrap` seulement ; les images sont téléchargées par le kubelet de **chaque nœud**, qui ne lit que les Secrets cités par `imagePullSecrets`.

**Étape 3 : vérifier la fusion des valeurs**

```bash
cd ~/padel365-k8s/charts/padel365
helm template padel365 . -f values-dev.yaml -f ~/mes-valeurs.yaml --show-only templates/api-deployment.yaml
helm template padel365 . -f values-dev.yaml -f ~/mes-valeurs.yaml --show-only templates/web-deployment.yaml
helm template padel365 . -f values-dev.yaml -f ~/mes-valeurs.yaml --show-only templates/services.yaml
```

On lit `replicas: 2`, les deux images en `:1.4.0`, et `type: NodePort` / `nodePort: 30365` pour `padel365-web`.

1. De `values-dev.yaml` (`api.image.tag: "1.4.0"`) : `mes-valeurs.yaml` ne remplace que les clés qu'il contient.
2. `values-dev.yaml` l'emporterait sur les clés communes : `api.replicas` reviendrait à `1` au lieu de `2`. Le dernier fichier gagne, clé par clé.
3. `values.yaml` est commun à tous les environnements et versionné : un réglage propre à un cluster va dans un fichier de valeurs à part.

### Exercice 4 : déployer et vérifier

**Étape 1 : installer la release**

```bash
helm upgrade --install padel365 . -n padel365-dev -f values-dev.yaml -f ~/mes-valeurs.yaml   # (à trouver)
kubectl get pods -n padel365-dev --watch                                                       # (à trouver) ; Ctrl+C quand les 4 pods sont 1/1
```

4 pods `Running 1/1` (2 `padel365-api`, 1 `padel365-web`, `padel365-db-0`), en moins d'une minute.

**Étape 2 : vérifier la version servie**

```bash
helm list -n padel365-dev
kubectl get svc -n padel365-dev
kubectl get nodes -o wide
NOEUD=<INTERNAL-IP d'un nœud>
curl $NOEUD:30365/api/version
```

Release `padel365` en `deployed` ; `padel365-web` en `NodePort` `80:30365` ; réponse `{"application":"padel365-api","version":"1.4.0","commit":"1.4.0"}`.

**Étape 3 : supprimer un pod de l'API**

```bash
# deuxième terminal
kubectl get pods -n padel365-dev -l app=padel365-api -o wide --watch
# premier terminal
kubectl get pods -n padel365-dev -l app=padel365-api
kubectl delete pod -n padel365-dev <nom-du-pod>
kubectl get deploy,rs -n padel365-dev -l app=padel365-api
```

1. Un pod passe `Terminating`, un nouveau apparaît en `ContainerCreating` puis `Running`. Le **ReplicaSet** recrée le pod (le Deployment, lui, gère les ReplicaSets lors des mises à jour).
2. Selon l'ordonnanceur : rien ne garantit deux nœuds différents sans règle d'anti-affinité (`podAntiAffinity`) ou de répartition (`topologySpreadConstraints`).
3. Compose : rien ne relance un conteneur arrêté sans politique `restart`, et la perte de l'hôte arrête tout.

**Étape 4 : subir une livraison défectueuse**

```bash
helm upgrade padel365 . -n padel365-dev --reuse-values --set api.image.tag=1.4.1-introuvable
helm history padel365 -n padel365-dev
kubectl get pods -n padel365-dev -l app=padel365-api
curl $NOEUD:30365/api/version
```

1. `ErrImagePull` puis `ImagePullBackOff` ; les deux anciens pods tournent toujours ; `/api/version` répond `1.4.0`.
2. 25 % de 2 = 0,5, arrondi à **0** : aucun pod ancien n'est supprimé tant que le nouveau n'est pas prêt (`maxSurge` 25 % arrondi au supérieur = 1 pod en plus). La mauvaise livraison reste bloquée sans couper le service.
3. Helm vérifie que l'API Server **accepte** les objets ; il ne vérifie pas que les pods démarrent. D'où `--wait` / `--atomic` en pipeline.

**Étape 5 : revenir à la version saine**

```bash
helm history padel365 -n padel365-dev                 # (à trouver)
helm rollback padel365 1 -n padel365-dev              # (à trouver)
kubectl describe pods -n padel365-dev -l app=padel365-api   # ligne Image: …/api:1.4.0
```

1. Révision 3, qui reproduit la révision 1 (« Rollback to 1 »).
2. `kubectl describe pods -n padel365-dev -l app=padel365-api` : ligne `Image:` de chaque pod (ou `kubectl get pods … -o wide` puis `describe` d'un pod).

**Étape 6 : ce que coûte le déploiement**

```bash
kubectl get pods -n padel365-dev -o custom-columns='POD:.metadata.name,CPU:.spec.containers[0].resources.requests.cpu,MEMOIRE:.spec.containers[0].resources.requests.memory'
```

1. API 2 × 256Mi + web 32Mi + base 256Mi = **800Mi**.
2. 3 × 384Mi + 2 × 32Mi + 256Mi = **1 472Mi**.
3. L'ordonnanceur place les pods selon leurs `requests`, pas selon leur consommation réelle : un nœud « plein » de réservations n'accepte plus de pods, et il faut ajouter des nœuds payants même s'ils tournent à vide.

**Étape 7 : désinstaller la release**

```bash
helm uninstall padel365 -n padel365-dev
kubectl get all,pvc -n padel365-dev
kubectl delete namespace padel365-dev
```

1. Tous les objets du chart, retrouvés par la release (Helm garde un manifeste par révision dans un Secret `sh.helm.release.v1.padel365.v<N>` du namespace).
2. Le **PVC** `data-padel365-db-0` : créé par le StatefulSet (`volumeClaimTemplates`), pas par Helm ; Kubernetes ne supprime pas les volumes d'un StatefulSet, pour protéger les données. `kubectl delete namespace` le supprime.

## Rejoué le 6 décembre 2026 (chart simplifié)

Atelier rejoué de bout en bout dans un namespace de test (`test-lab03`, NodePort 30366), avec le chart simplifié et les fichiers de [solution/](solution/) : 0 `???`, `helm lint` OK ; 4 pods `Running 1/1` en moins de 30 s, **0 redémarrage** ; `curl …/api/version` → `"version":"1.4.0","commit":"1.4.0"` ; pod supprimé recréé par le ReplicaSet ; tag `1.4.1-introuvable` : nouveau pod `ImagePullBackOff`, les deux anciens servent toujours, révision 2 `deployed` ; `helm rollback padel365 1` → révision 3 « Rollback to 1 », pods en `api:1.4.0` ; requests API 100m / 256Mi, base 100m / 256Mi, web 50m / 32Mi ; après `helm uninstall`, seul le PVC `data-padel365-db-0` reste.

## Points de vigilance

* **Une seule sonde, `readinessProbe`** (chart simplifié le 6 décembre 2026) : sans `livenessProbe`, plus de redémarrage en boucle pendant le démarrage de Spring Boot (cause des `Killing` et `502` constatés au premier test) ; la `readinessProbe` reste pour que `rollout status` et le frontend attendent que l'API réponde. Sondes déjà écrites dans le template : le stagiaire n'y touche pas.

* **`helm lint` passe avec les `???`** (vérifié) : seul `grep -c "???"` les détecte. Avec `???` sous `resources:`, l'API Server refuse ensuite le Deployment.
* **`--reuse-values` puis évolution du chart** : sans objet ici (le chart ne change pas), mais à signaler si un stagiaire modifie `values.yaml` entre deux `upgrade`.
* **Désinstallation obligatoire** : l'Atelier 06 fait déployer `padel365-dev` par Argo CD ; une release Helm restante entrerait en conflit avec ses objets.

## Repris d'`Inspiration/`

* `Inspiration/Helm/` : tableau des termes Helm (chart, values, release, révision), `helm template --set` pour voir l'effet d'une valeur, questions sur `include "…labels"` et `version` / `appVersion`, livraison défectueuse par `--reuse-values --set …tag=…` suivie de `helm history` et `helm rollback`, indice `--wait` / `--atomic`, désinstallation et questions associées, marqueurs `???` dans un template.
* `Inspiration/kubernetes/` : chaîne Deployment → ReplicaSet → Pods, suppression d'un pod observée en direct dans un second terminal (`--watch`), rolling update qui préserve le service pendant une mauvaise livraison (`maxUnavailable`).
