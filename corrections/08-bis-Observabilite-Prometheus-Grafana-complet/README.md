# Corrigé formateur — Atelier 08 bis : Observabilité avec Prometheus et Grafana, version complète

> Confidentiel : à diffuser uniquement en fin d'atelier. Chapitre 9 du programme MG7080, objectif 8. Durée : 50 min (après 20 min de cours).

Version complète de l'[Atelier 08](../08-Observabilite-Prometheus-Grafana/README.md) (réorganisé le 11 décembre 2026 : l'ancien Atelier 08 devient 08 bis, la version guidée devient 08). L'atelier suit exactement les trois **mises en situation** du programme : exposer les métriques (exercice 1), configurer leur collecte avec Prometheus (exercice 2), construire un tableau de bord Grafana (exercice 3).

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 5 min | Étape 0 : lancement de `kube-prometheus-stack` (ses pods démarrent pendant l'exercice 1), clone de la branche de départ |
| 15 min | Exercice 1 : lecture de la configuration, dépendance Micrometer, construction et publication de l'image (3 à 4 min de build) |
| 17 min | Exercice 2 : secret du registre, déploiement Helm, `ServiceMonitor`, cible **up**, charge `k6`, une métrique dans Prometheus |
| 10 min | Exercice 3 : import du tableau RED, panneau personnel |
| 3 min | Nettoyage, « À retenir », transition vers le chapitre 10 |

Si le temps manque : réduire l'exercice 3 à l'import du tableau RED, et montrer l'ajout du panneau au vidéoprojecteur.

## Ce que le stagiaire doit trouver

* **Branche de départ** : le chart simplifié ne contient pas de `ServiceMonitor` (`monitoring.yaml` supprimé) : le stagiaire l'écrit, rien ne lui donne la solution.
* Solution : [solution/servicemonitor.yaml](solution/servicemonitor.yaml), appliquée par `kubectl apply -n padel365-dev -f ~/servicemonitor.yaml`.

## Préparation (avant la session)

### Branche `pratique-9.1-depart`

À créer à partir de `main` (après le commit `.gitattributes`), puis protéger comme les autres branches de départ :

1. Dans `api/pom.xml`, supprimer le bloc :

    ```xml
        <dependency>
          <groupId>io.micrometer</groupId>
          <artifactId>micrometer-registry-prometheus</artifactId>
        </dependency>
    ```

    Rien d'autre : le commentaire `<!-- Observabilité … -->` et `spring-boot-starter-actuator` restent. Vérifié : sans cette dépendance, l'API compile et ses 13 tests passent (le compteur de `MatchService` s'enregistre dans le registre Micrometer interne).

2. Ne pas toucher à `values-dev.yaml` : le `ServiceMonitor` est écrit à part (`~/servicemonitor.yaml`), le chart n'en contient pas.

Commit : `chore: préparer la pratique 9.1`.

### Usine et cluster

* **Registre :** l'énoncé utilise `<registre>/padel365/padel365/api` avec le tag `metriques-<prenom>`, le même dépôt d'images que le pipeline Jenkins. Communiquer l'adresse exacte du registre de l'usine, et vérifier qu'un compte **Developer** peut y pousser avec un jeton `write_registry`.
* **Certificat du registre :** les nœuds du cluster (containerd) et Docker sur `bootstrap` doivent faire confiance au certificat HTTPS de l'usine. Avec un certificat public (Let's Encrypt), rien à faire. Avec un certificat interne, il faut le déclarer à containerd sur les 3 nœuds et à Docker sur `bootstrap` : à éviter.
* **Pile de supervision :** installée par chaque stagiaire dans **son** cluster (étape 0). Chart `kube-prometheus-stack` **94.4.0** (Prometheus v3.16, Grafana 13.3.2, opérateur v0.95.2), compatible Kubernetes ≥ 1.25. Rendu vérifié avec `helm template` : Services `kube-prometheus-stack-grafana` (NodePort 30300) et `kube-prometheus-stack-prometheus` (NodePort 30090), sélecteur `release: kube-prometheus-stack`, Alertmanager absent.

## Corrigé, exercice par exercice

### Étape 0 : préparer l'environnement

```bash
ssh bootstrap
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts   # le dépôt de charts
helm repo update                                                                       # la liste à jour
helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  --version 94.4.0 --namespace monitoring --create-namespace \
  --set alertmanager.enabled=false --set grafana.adminPassword=padel365 \
  --set grafana.sidecar.dashboards.provider.allowUiUpdates=true \
  --set grafana.service.type=NodePort --set grafana.service.nodePort=30300 \
  --set prometheus.service.type=NodePort --set prometheus.service.nodePort=30090 \
  --set prometheus.prometheusSpec.retention=1d                                         # rend la main tout de suite
git clone "$GITLAB_URL/padel365/padel365.git" ~/padel365
cd ~/padel365 && git fetch origin && git switch pratique-9.1-depart
```

*Explication :* on lance la pile en premier, car ses pods mettent quelques minutes à démarrer ; ils seront prêts à l'exercice 2. Le nom de release `kube-prometheus-stack` compte : c'est l'étiquette que Prometheus exige sur les `ServiceMonitor`.

### Exercice 1 : exposer les métriques de l'application

**Étape 1 : lire la configuration** (passages extraits et expliqués dans l'énoncé ; commandes facultatives)

1. `/actuator/prometheus` (ligne `include: health,info,prometheus`).
2. `application=padel365-api` (ligne `application: ${spring.application.name}`, qui vaut `padel365-api`).
3. `padel365_matchs_enregistres_total` : le nom du code `padel365.matchs.enregistres`, points remplacés par `_`, suffixe `_total` des compteurs.
4. L'**activité** de l'application : c'est une métrique **métier** (les métriques techniques, mémoire ou processeur, sont fournies par Spring Boot sans rien écrire).
5. La bibliothèque `micrometer-registry-prometheus`, qui écrit les mesures au format de Prometheus (ajoutée à l'étape 2).

*À dire :* le stagiaire n'a pas à comprendre le Java ; il doit retenir que l'**équipe de développement** a préparé la mesure (Actuator + compteur), et que l'exploitation n'a plus qu'à **l'exposer** et la **collecter**.

**Étape 2 : ajouter le format Prometheus**

```bash
micro api/pom.xml                                   # coller le bloc micrometer-registry-prometheus avant </dependencies>
grep -n "micrometer-registry-prometheus" api/pom.xml   # une ligne doit s'afficher
```

*Explication :* Spring Boot **mesure** déjà tout (Micrometer, via l'Actuator) ; il lui manque seulement le **format** que Prometheus sait lire. Ajouter cette bibliothèque fait apparaître `/actuator/prometheus`. Pas de version : Spring Boot choisit celle qui lui correspond.

**Étape 3 : construire et publier l'image**

```bash
export IMAGE=$REGISTRE/padel365/padel365/api
export TAG=metriques-<prenom>
docker login $REGISTRE -u <identifiant>     # mot de passe : jeton avec write_registry
docker build -t $IMAGE:$TAG api             # 3 à 4 min
docker push $IMAGE:$TAG
```

**Si ça bloque :** `unauthorized` / `denied` → le jeton n'a pas `write_registry`. `permission denied … docker.sock` → rouvrir `ssh bootstrap`.

### Exercice 2 : configurer la collecte avec Prometheus

**Étape 1 : déployer l'API** (commandes données : namespace, secret `registre-usine`, `patch serviceaccount`, `helm upgrade --install … --set api.image.tag=$TAG …`, deux `rollout status`). Attendu : `successfully rolled out` pour `padel365-api` puis `padel365-web`.

**Étape 2 : relever les deux adresses de `k8s-control`** (interne dans `NOEUD` pour le terminal, publique pour le navigateur)

```bash
kubectl get nodes -o wide     # colonne INTERNAL-IP
NOEUD=172.31.44.253           # une INTERNAL-IP affichée
```

**Étape 3 : écrire le ServiceMonitor** ([solution/servicemonitor.yaml](solution/servicemonitor.yaml))

```bash
kubectl -n padel365-dev get svc padel365-api -o yaml          # étiquette app: padel365-api, port nommé http
micro ~/servicemonitor.yaml
kubectl apply -n padel365-dev -f ~/servicemonitor.yaml
kubectl -n padel365-dev get servicemonitor                     # padel365-api
```

```yaml
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: padel365-api
  labels:
    release: kube-prometheus-stack      # sans elle, Prometheus ignore ce ServiceMonitor
spec:
  selector:
    matchLabels:
      app: padel365-api                 # le Service visé, par son étiquette
  endpoints:
    - port: http                        # le NOM du port du Service, pas son numéro
      path: /actuator/prometheus
      interval: 15s
```

1. **Sans l'étiquette `release`** : Prometheus l'ignorerait, car la pile ne retient que les `ServiceMonitor` portant `release: kube-prometheus-stack` (`serviceMonitorSelector`). **Aucune erreur** : `kubectl apply` réussit, mais la cible n'apparaît jamais dans `/targets`. C'est le piège le plus fréquent.

    La preuve, à montrer au groupe (vérifié sur le cluster le 8 décembre 2026) :

    ```bash
    kubectl -n monitoring get prometheus kube-prometheus-stack-prometheus -o jsonpath='{.spec.serviceMonitorSelector}'
    # {"matchLabels":{"release":"kube-prometheus-stack"}}
    ```
2. **Pourquoi à côté de l'application ?** La collecte voyage avec l'application : elle est créée dans chaque environnement, relue en Merge Request, et l'équipe n'a pas besoin des droits sur la configuration de Prometheus. L'opérateur Prometheus lit ces objets et met à jour Prometheus tout seul.

**Étape 4 : vérifier la cible** : `http://<IP publique de k8s-control>:30090/targets` (navigateur, adresse PUBLIQUE ; le terminal, lui, utilise l'adresse INTERNE rangée dans `NOEUD`), groupe `serviceMonitor/padel365-dev/padel365-api/0`, **`1 / 1 up`**, en moins d'une minute.

**Si ça bloque :** pas de cible → `ServiceMonitor` absent ou étiquette `release` manquante. Cible `DOWN` en `404` → l'image ne contient pas la dépendance de l'exercice 1 : reconstruire avec un **nouveau** tag. Page inaccessible → ports 30000-32767 filtrés par le réseau de l'entreprise : secours par le port 80 (Atelier 00).

**Étape 5 : générer du trafic et lire une métrique**

```bash
# deuxième terminal
cd ~/padel365
NOEUD=172.31.32.239                     # nouveau terminal : adresse interne de k8s-control
k6 run --quiet -e BASE_URL=http://$NOEUD:30365 charge/samedi-soir.js
# premier terminal, trois fois
curl -X POST $NOEUD:30365/api/matchs -H 'Content-Type: application/json' -d '{"joueLe":"2026-12-01","lieu":"Atelier 08","joueurA1":1,"joueurA2":2,"joueurB1":3,"joueurB2":4,"score":"6-4 6-3"}'
```

Puis, dans Prometheus (`:30090/query`) : `padel365_matchs_enregistres_total` → **3** (la charge `samedi-soir.js` ne fait que des `GET` : elle n'ajoute aucun match).

1. C'est un **compteur** : il augmente de 1 à chaque match et **ne baisse jamais**. Il repart seulement à 0 si le pod redémarre. C'est pourquoi on regarde sa **progression** (`increase`, exercice 3), pas sa valeur brute.
2. **L'équipe Padel365**, dans son code (`Counter.builder` dans `MatchService`, vu à l'exercice 1). Les métriques `http_server_requests_…` et `jvm_…`, elles, viennent de Spring Boot sans rien écrire. C'est la différence entre une métrique **technique** et une métrique **métier**.

### Exercice 3 : construire le tableau de bord Grafana

**Étape 1 : importer le tableau RED**

```bash
kubectl -n monitoring create configmap padel365-red --from-file=monitoring/grafana-padel365-red.json
kubectl -n monitoring label configmap padel365-red grafana_dashboard=1
```

Puis `http://<IP du nœud>:30300/d/padel365-red`, `admin` / `padel365`, namespace `padel365-dev`.

*Explication :* le tableau de bord est un **fichier JSON versionné** dans le dépôt. Grafana surveille les ConfigMaps étiquetées `grafana_dashboard=1` et les charge en moins d'une minute : c'est un import « comme du code », sans clic.

1. **R** : « Rate : requêtes par seconde » ; **E** : « Errors : taux de réponses 5xx » ; **D** : « Duration : latence p95 ». Mémoire JVM et CPU sont des indicateurs de **saturation** (méthode USE).
2. Oui : **3** matchs. `samedi-soir.js` n'en ajoute **aucun** (que des `GET`).

**Étape 2 : ajouter son propre panneau** (parcours cliqué de l'énoncé). Requête attendue :

```promql
sum(increase(padel365_matchs_enregistres_total{namespace="$namespace"}[5m]))
```

| Morceau | Rôle |
| :--- | :--- |
| `padel365_matchs_enregistres_total` | le compteur métier |
| `{namespace="$namespace"}` | la variable choisie en haut du tableau |
| `increase(…[5m])` | combien il a augmenté pendant les 5 dernières minutes |
| `sum(…)` | additionne toutes les instances (tous les pods de l'API) |

Valeur affichée : environ **3** (3,1 lors du rejeu du 7 décembre 2026) : `increase` **extrapole** aux bords de la fenêtre, d'où les décimales. C'est normal ; le dire si un stagiaire s'en étonne.

1. Le compteur brut est un **cumul** depuis le démarrage du pod ; `increase(…[5m])` donne le nombre de matchs des **5 dernières minutes**, et compense les remises à zéro au redémarrage.
2. **Exporter** le JSON du tableau (menu *Export* du tableau) et le **versionner** dans `monitoring/` par une Merge Request, comme le tableau RED : il sera rechargé par la ConfigMap à chaque installation.

**Étape 3 : libérer le cluster**

```bash
kubectl -n monitoring delete configmap padel365-red
helm uninstall padel365 -n padel365-dev
kubectl delete namespace padel365-dev
```

## Points de vigilance

* **Mémoire du cluster :** la pile ajoute environ 1 à 1,5 Gio de pods (Prometheus, Grafana, opérateur, kube-state-metrics, node-exporter). Sur des nœuds `t3.medium`, ça tient ; si des pods restent `Pending`, vérifier avec `kubectl describe pod` et supprimer les déploiements des ateliers précédents.
* **Ports 30300 / 30090 :** déjà pris si une ancienne supervision (formation Kubernetes) est installée sur le cluster ; l'indice de l'étape 0 traite le cas.
* **Accès à l'API :** par le frontend en NodePort `30365` (`$NOEUD:30365`, adresse interne d'un nœud) : pas de tunnel à ouvrir. `provided port is already allocated` : un Service des Ateliers 03 ou 06 occupe encore `30365`.
* **`k6` :** au premier plan, dans un deuxième terminal ; `-e BASE_URL=http://<IP interne>:30365`. Le résumé s'affiche à la fin ; `Ctrl+C` l'arrête.
* **Tableau RED :** ConfigMap `padel365-red` étiquetée `grafana_dashboard=1` dans `monitoring`, chargée par le sidecar de Grafana en moins d'une minute. Sans `allowUiUpdates=true` à l'installation (étape 0.1), l'enregistrement du panneau personnel est refusé (tableau provisionné) : relancer la commande de l'étape 0.1. `AlreadyExists` à la création : `kubectl -n monitoring delete configmap padel365-red`, puis recommencer.
* **Variable `Namespace` du tableau RED :** elle est vide tant que Prometheus n'a collecté aucune requête HTTP de l'API ; lancer la charge avant d'ouvrir Grafana.
* **Ajout du panneau dans Grafana 13 (étape 3) :** en mode édition, le volet **Add** s'ouvre par le **+** bleu de la barre d'icônes de droite (*Add new element*). Le champ **Title** n'apparaît qu'après le choix d'une visualisation : après **Run queries**, cliquer sur la suggestion **Time series**, puis **Panel options** → **Title**. Après **Save** (confirmé dans le volet *Save dashboard*) et **Back**, le tableau reste en mode édition : **Exit edit**. Parcours vérifié le 5 décembre 2026 et illustré par les captures de l'énoncé.

## Testé

**Rejoué sur l'usine réelle le 7 décembre 2026, après allègement** (compte `testeur2`, branche `pratique-9.1-depart` réelle, commandes de l'énoncé) : lecture (`padel365.matchs.enregistres`, `include: health,info,prometheus`) ; dépendance ajoutée, image `metriques-testeur2` construite et publiée ; déploiement Helm (`padel365-api` et `padel365-web` *successfully rolled out*) ; `ServiceMonitor` de la solution appliqué : cible `serviceMonitor/padel365-dev/padel365-api/0` **up** en 20 s ; `k6` 0 % d'échec ; 3 matchs (`201`) ; `padel365_matchs_enregistres_total` → **3** ; requête du panneau `sum(increase(…[5m]))` → 3,1 ; tableau RED chargé par la ConfigMap en 20 s (6 panneaux) ; nettoyage OK. Ajout du panneau **rejoué dans Grafana 13** (navigateur piloté, même soir) en suivant l'énoncé mot à mot : **Edit**, **+** bleu de la barre de droite (*Add new element*), vignette **Panel**, **Edit visualization**, **Code**, requête, **Run queries**, première suggestion **Time series**, **Title**, **Save** ×2, **Back**, **Exit edit** : panneau « Matchs enregistrés (5 min) - testeur2 » enregistré (version 2 du tableau), courbe à 3. Seul ajout à l'énoncé : les suggestions apparaissent quelques secondes après **Run queries**.

### Test sur AWS Academy (5 décembre 2026, stagiaire `adam`)

Atelier rejoué de bout en bout sur le cluster kubeadm 1.30 de la formation : image `metriques-adam` construite et publiée dans le registre de l'usine, cible `serviceMonitor/padel365-dev/padel365-api/0` **UP** en moins d'une minute, tableau RED importé (`"status":"success"`), trois matchs enregistrés (`201`), panne à 20 % : le panneau **Errors** dépasse 5 % en une à deux minutes et plafonne à 15-17 % à la fin des 4 minutes de charge (fenêtre de 5 minutes) ; alerte `Padel365TauxErreursEleve` vue en **Pending**. Panneau « Matchs enregistrés (5 min) - adam » enregistré (version 2 du tableau), pic à 3 matchs, la charge `k6` n'en ajoute aucun.

**Version simplifiée rejouée le 6 décembre 2026** (compte `testeur`, image `metriques-adam`) : frontend en NodePort 30365 (il fallait `web.image.repo`, ajouté depuis : sans lui, `ImagePullBackOff` sur `registry.usine.local`), `curl $NOEUD:30365/api/version` → `"commit":"metriques-adam"` ; cible **up** ; `k6` par `-e BASE_URL=http://<IP interne>:30365` (100 % de checks) ; trois matchs créés ; tableau chargé par ConfigMap en 10 s ; enregistrement refusé sans `allowUiUpdates` (`Cannot save provisioned dashboard`), accepté avec ; panne à 20 % : 14,5 % d'erreurs sur 5 min après une minute de charge. Non rejoué ce jour-là : la `PrometheusRule` et l'alerte `Pending` (testées le 5 décembre).

**Attention** : la liaison SSH du poste de la formatrice vers `bootstrap` a coupé deux fois pendant une charge `k6` au premier plan (rien côté `bootstrap` : ni manque de mémoire, ni erreur `sshd`). En salle, si CloudShell perd la connexion, se reconnecter (`ssh bootstrap`) et relancer `k6`.
