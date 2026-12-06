# Corrigé formateur — Atelier 08 : Observabilité avec Prometheus et Grafana

> Confidentiel : à diffuser uniquement en fin d'atelier. Chapitre 9 du programme MG7080, objectif 8. Durée : 1 h (après 20 min de cours).

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 5 min | Étape 0 : lancement de `kube-prometheus-stack` (ses pods démarrent pendant l'exercice 1), clone de la branche de départ |
| 15 min | Exercice 1 : lecture de la configuration, dépendance Micrometer, construction et publication de l'image (3 à 4 min de build) |
| 20 min | Exercice 2 : secret du registre, déploiement Helm, `/actuator/prometheus`, `ServiceMonitor`, cible **up**, charge `k6`, requêtes PromQL |
| 17 min | Exercice 3 : import du tableau RED, panne simulée et alerte `Pending`, panneau personnel |
| 3 min | Nettoyage, « À retenir », transition vers le chapitre 10 |

Si le temps manque : sauter l'étape 3 de l'exercice 2 (lecture du `ServiceMonitor`, à commenter à l'oral) et réduire l'exercice 3 à l'import et à l'alerte.

## Ce que le stagiaire doit trouver

Le stagiaire écrit lui-même ; aider en renvoyant à l'indice suivant, jamais à la solution.

* **Branche de départ** : supprimer aussi `charts/padel365/templates/monitoring.yaml`, qui contient la solution.
* Solutions : [solution/](solution/) (ServiceMonitor, alerte, requêtes). Validées par schéma et par `promtool`, pas sur un cluster.
* Application : `kubectl apply -n padel365-dev -f ~/servicemonitor.yaml`, puis `~/alerte.yaml`.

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

2. Ne pas toucher à `values-dev.yaml` : l'énoncé active le `ServiceMonitor` et la `PrometheusRule` par `--set`, sans passer par ce fichier.

Commit : `chore: préparer la pratique 9.1`.

### Usine et cluster

* **Registre :** l'énoncé utilise `<registre>/padel365/padel365/api` avec le tag `metriques-<prenom>`, le même dépôt d'images que le pipeline Jenkins. Communiquer l'adresse exacte du registre de l'usine, et vérifier qu'un compte **Developer** peut y pousser avec un jeton `write_registry`.
* **Certificat du registre :** les nœuds du cluster (containerd) et Docker sur `bootstrap` doivent faire confiance au certificat HTTPS de l'usine. Avec un certificat public (Let's Encrypt), rien à faire. Avec un certificat interne, il faut le déclarer à containerd sur les 3 nœuds et à Docker sur `bootstrap` : à éviter.
* **Pile de supervision :** installée par chaque stagiaire dans **son** cluster (étape 0). Chart `kube-prometheus-stack` **94.4.0** (Prometheus v3.16, Grafana 13.3.2, opérateur v0.95.2), compatible Kubernetes ≥ 1.25. Rendu vérifié avec `helm template` : Services `kube-prometheus-stack-grafana` (NodePort 30300) et `kube-prometheus-stack-prometheus` (NodePort 30090), sélecteur `release: kube-prometheus-stack`, Alertmanager absent.
* **Démonstration OpenTelemetry** (encadré « Pour aller plus loin ») : un OpenTelemetry Collector (`otel-collector:4318`) et Grafana Tempo sur le cluster du formateur, puis `--set api.otel.enabled=true` et `--set api.demo.latenceClassementMs=2000`.

## Réponses attendues

**Exercice 1, étape 1**
1. `health`, `info` et `prometheus` (`management.endpoints.web.exposure.include`).
2. `application=padel365-api` sur toutes les métriques (`management.metrics.tags`). Elle filtre les requêtes PromQL et les tableaux de bord sur cette application quand plusieurs applications partagent le même Prometheus.
3. `padel365.matchs.enregistres`. Prometheus l'expose sous le nom `padel365_matchs_enregistres_total` (points remplacés par `_`, suffixe `_total` des compteurs). Pour information, si un stagiaire demande : il augmente de 1 à chaque match enregistré ; pas besoin de lire le code pour l'atelier.

**Exercice 2, étape 3**
1. Par les étiquettes du Service (`selector.matchLabels: app: padel365-api`) et le **nom** du port (`port: http`) ; chemin `/actuator/prometheus`, toutes les 15 s.
2. Prometheus l'ignorerait : la pile ne retient que les `ServiceMonitor` portant `release: kube-prometheus-stack` (`serviceMonitorSelector`). La cible n'apparaîtrait pas dans `/targets`.
3. La collecte voyage avec l'application : le même chart la crée dans chaque environnement (`dev`, `prod`), elle est relue en Merge Request, et l'équipe applicative n'a pas besoin des droits sur la configuration de Prometheus.

**Exercice 2, étape 5**
1. C'est un **compteur** : il ne fait qu'augmenter depuis le démarrage du pod. Sa valeur brute ne dit rien ; c'est sa vitesse d'augmentation (`rate`) qui donne un débit en requêtes par seconde.
2. La fenêtre de calcul : le débit moyen sur la dernière minute.
3. Dépend de la charge ; en général `/api/classement`, qui calcule le classement de tous les joueurs. Le p95 montre ce que vit 1 utilisateur sur 20 ; une moyenne masque les requêtes lentes derrière une majorité de requêtes rapides.

**Exercice 3, étape 1**
1. **R** : « Rate : requêtes par seconde » ; **E** : « Errors : taux de réponses 5xx » ; **D** : « Duration : latence p95 ». Mémoire JVM et CPU sont des indicateurs de **saturation** (méthode USE).
2. Oui : 3 matchs. `samedi-soir.js` ne fait que des `GET` : il n'en ajoute aucun. Le compteur repart à 0 si le pod redémarre (d'où `increase` à l'étape 3, qui gère les remises à zéro).

**Exercice 3, étape 2**
1. Après **10 minutes** de condition vraie (`for: 10m`) : on ne réveille pas l'astreinte pour un pic de quelques secondes. Le seuil est de 5 % d'erreurs sur 5 minutes.
2. Par les utilisateurs, comme le samedi soir du contexte métier : c'est ce que l'atelier corrige.

**Exercice 3, étape 3**
1. Le compteur brut donne le cumul depuis le démarrage ; `increase(…[5m])` donne le nombre de matchs enregistrés pendant les 5 dernières minutes, en compensant les redémarrages du pod.
2. Exporter le JSON du tableau de bord et le versionner dans `monitoring/` par une Merge Request, comme le tableau RED ; idéalement, le faire provisionner automatiquement (ConfigMap lue par Grafana).

## Points de vigilance

* **Mémoire du cluster :** la pile ajoute environ 1 à 1,5 Gio de pods (Prometheus, Grafana, opérateur, kube-state-metrics, node-exporter). Sur des nœuds `t3.medium`, ça tient ; si des pods restent `Pending`, vérifier avec `kubectl describe pod` et supprimer les déploiements des ateliers précédents.
* **Ports 30300 / 30090 :** déjà pris si une ancienne supervision (formation Kubernetes) est installée sur le cluster ; l'indice de l'étape 0 traite le cas.
* **Accès à l'API :** par le frontend en NodePort `30365` (`$NOEUD:30365`, adresse interne d'un nœud) : pas de tunnel, rien à relancer après le `helm upgrade` de la panne. `provided port is already allocated` : un Service des Ateliers 03 ou 06 occupe encore `30365`.
* **`k6` :** au premier plan, dans un deuxième terminal ; `-e BASE_URL=http://<IP interne>:30365`. Le résumé s'affiche à la fin ; `Ctrl+C` l'arrête.
* **Tableau RED :** ConfigMap `padel365-red` étiquetée `grafana_dashboard=1` dans `monitoring`, chargée par le sidecar de Grafana en moins d'une minute. Sans `allowUiUpdates=true` à l'installation (étape 0.1), l'enregistrement du panneau personnel est refusé (tableau provisionné) : relancer la commande de l'étape 0.1. `AlreadyExists` à la création : `kubectl -n monitoring delete configmap padel365-red`, puis recommencer.
* **Alerte `Pending` :** il faut une minute ou deux de taux d'erreurs au-dessus de 5 % (fenêtre de 5 minutes, évaluation toutes les 30 s). Les stagiaires ne verront pas `Firing` dans le temps imparti : le dire, c'est le sujet de la question.
* **Variable `Namespace` du tableau RED :** elle est vide tant que Prometheus n'a collecté aucune requête HTTP de l'API ; lancer la charge avant d'ouvrir Grafana.
* **Ajout du panneau dans Grafana 13 (étape 3) :** en mode édition, le volet **Add** s'ouvre par le **+** bleu de la barre d'icônes de droite (*Add new element*). Le champ **Title** n'apparaît qu'après le choix d'une visualisation : après **Run queries**, cliquer sur la suggestion **Time series**, puis **Panel options** → **Title**. Après **Save** (confirmé dans le volet *Save dashboard*) et **Back**, le tableau reste en mode édition : **Exit edit**. Parcours vérifié le 5 décembre 2026 et illustré par les captures de l'énoncé.
* **Requête 3 vide :** tant qu'aucune réponse 5xx n'existe, la requête du taux d'erreurs renvoie *Empty query result* ; c'est normal avant la panne simulée (indice ajouté dans l'énoncé).

## Test sur AWS Academy (5 décembre 2026, stagiaire `adam`)

Atelier rejoué de bout en bout sur le cluster kubeadm 1.30 de la formation : image `metriques-adam` construite et publiée dans le registre de l'usine, cible `serviceMonitor/padel365-dev/padel365-api/0` **UP** en moins d'une minute, tableau RED importé (`"status":"success"`), trois matchs enregistrés (`201`), panne à 20 % : le panneau **Errors** dépasse 5 % en une à deux minutes et plafonne à 15-17 % à la fin des 4 minutes de charge (fenêtre de 5 minutes) ; alerte `Padel365TauxErreursEleve` vue en **Pending**. Panneau « Matchs enregistrés (5 min) - adam » enregistré (version 2 du tableau), pic à 3 matchs, la charge `k6` n'en ajoute aucun.

**Version simplifiée rejouée le 6 décembre 2026** (compte `testeur`, image `metriques-adam`) : frontend en NodePort 30365 (il fallait `web.image.repo`, ajouté depuis : sans lui, `ImagePullBackOff` sur `registry.usine.local`), `curl $NOEUD:30365/api/version` → `"commit":"metriques-adam"` ; cible **up** ; `k6` par `-e BASE_URL=http://<IP interne>:30365` (100 % de checks) ; trois matchs créés ; tableau chargé par ConfigMap en 10 s ; enregistrement refusé sans `allowUiUpdates` (`Cannot save provisioned dashboard`), accepté avec ; panne à 20 % : 14,5 % d'erreurs sur 5 min après une minute de charge. Non rejoué ce jour-là : la `PrometheusRule` et l'alerte `Pending` (testées le 5 décembre).

**Attention** : la liaison SSH du poste de la formatrice vers `bootstrap` a coupé deux fois pendant une charge `k6` au premier plan (rien côté `bootstrap` : ni manque de mémoire, ni erreur `sshd`). En salle, si CloudShell perd la connexion, se reconnecter (`ssh bootstrap`) et relancer `k6`.
