# Corrigé formateur — Atelier 06 bis : GitOps avec Argo CD, version complète

> Confidentiel. Chapitre 7 du programme MG7080, objectif 6. Durée : 55 min (Argo CD est préinstallé).

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 5 min | Étape 0 |
| 7 min | Avant de commencer (lecture) et exercice 1 : vérifier Argo CD, se connecter |
| 18 min | Exercice 2 : dépôt, application, première synchronisation |
| 10 min | Exercice 3 : dérive et réparation |
| (15 min) | Pour aller plus loin, facultatif : déploiement et retour arrière par Git |

## Préparation

1. Créer le projet `padel365/gitops` sur le GitLab de l'usine et y pousser `charts/` de Padel365 sur `main`.
2. Donner le rôle **Developer** aux stagiaires et autoriser les Developers à pousser sur `main` **de ce projet uniquement** : chacun n'écrit que dans `envs/testeur`. `preparer-gitlab.sh` (fiche 00) ne crée que le projet `padel365/padel365` : celui-ci est à créer à la main.
3. Publier les images `api` et `web` en **1.4.0** et **1.4.1** dans `registry.44-217-239-104.sslip.io/padel365/padel365/`. Les construire avec deux valeurs différentes de commit, sinon `/api/version` ne change pas (le champ `version` vient du `pom.xml` et reste `1.4.0`).
4. Jeton des stagiaires : `read_repository`, `write_repository`, `read_registry`.
5. **Argo CD est installé avec le cluster** : `create-cluster.sh`, étape 8 (« Argo CD (Atelier 06) »), lance `install-argocd.sh` sur `k8s-control` (namespace, `install.yaml` v3.6.1 en `--server-side`, Service en NodePort 30443, attente des Deployments ; journal `/tmp/install-argocd.log`). L'étape est sautée si `argocd-server` existe déjà.
   * Clusters créés **avant** cet ajout : la commande « Le matin » de l'Atelier 00 (`launch-bootstrap.sh`) fait `git pull` puis `cluster-create` : Argo CD s'installe alors tout seul. Sur `bootstrap`, `cluster-create` suffit aussi.
   * À vérifier la veille, sur chaque cluster : `ssh bootstrap kubectl get pods -n argocd` → 7 pods `Running`.

## Décisions à valider

* Un dossier `envs/testeur` par stagiaire plutôt qu'un dépôt chacun : plus simple, au prix d'un `git pull --rebase` avant chaque push.
* L'étape Jenkins « Déployer (GitOps) » n'est que lue (question 3) : elle modifie `values-dev.yaml`, que cet atelier n'utilise pas.

## Corrigé, exercice par exercice

Pour chaque étape : **les commandes** (commentées), **ce qu'on doit voir**, puis **les réponses**, expliquées comme on les dit au groupe. Exemples écrits pour le stagiaire **`testeur`** et l'usine actuelle (GitLab `https://gitlab.44-217-239-104.sslip.io`, registre `registry.44-217-239-104.sslip.io`, affichés par `echo $GITLAB_URL` et `echo $REGISTRE`) : pour un autre stagiaire, remplacer `testeur` par son prénom. Fichiers complets : [solution/values.yaml](solution/values.yaml) et [solution/application.yaml](solution/application.yaml).

L'atelier suit les **mises en situation** du programme : Git comme source de vérité (ex. 2 et 4), réconciliation (ex. 3), installation d'Argo CD (« Avant de commencer » et ex. 1).

### Étape 0 : préparer l'environnement

```bash
ssh bootstrap
kubectl delete namespace padel365-dev --ignore-not-found   # retire le Padel365 installé à la main (Atelier 03)
kubectl create namespace padel365-dev                      # namespace vide : Argo CD sera le seul à le gérer
read -s JETON                                              # coller le jeton GitLab, Entrée
kubectl create secret docker-registry gitlab-registry -n padel365-dev \
  --docker-server=$REGISTRE --docker-username=testeur --docker-password="$JETON"
cd ~
git clone "$GITLAB_URL/padel365/gitops.git"     # « already exists » : déjà cloné
cd ~/gitops
git fetch origin
git switch main                                  # branche de départ ; « Already on 'main' » : c'est bon
git pull origin main
git branch --show-current                        # main
ls                                               # charts  envs
```

*Explication :* deux outils ne doivent pas gérer le même namespace : la release Helm de l'Atelier 03 occuperait aussi le port 30365. Le secret `gitlab-registry` permet au cluster de télécharger les images privées ; le chart le cite dans `imagePullSecrets`.

### Exercice 1 : se connecter à Argo CD

```bash
kubectl get pods -n argocd                      # 7 pods Running, 1/1
kubectl get svc argocd-server -n argocd         # NodePort, 443:30443
kubectl get nodes -o wide                       # une INTERNAL-IP (ex. 172.31.44.253)
argocd admin initial-password -n argocd         # le mot de passe d'admin, à copier
NOEUD=172.31.44.253                             # l'INTERNAL-IP choisie
argocd login $NOEUD:30443 --username admin --insecure   # coller le mot de passe
```

Attendu : `'admin:login' logged in successfully`.

*Explication :* les quatre commandes de « Avant de commencer » sont celles du script `install-argocd.sh` : Argo CD n'est qu'une application Kubernetes de plus, dans son namespace. Le mot de passe initial est rangé dans le Secret `argocd-initial-admin-secret` ; `argocd admin initial-password` le lit. `--insecure` : le certificat d'Argo CD est auto-signé. Mot de passe oublié ou perdu par un stagiaire : relancer `argocd admin initial-password -n argocd` (le Secret reste tant que personne n'a changé le mot de passe). Si le Secret a disparu (`not found` : mot de passe changé avec `argocd account update-password`), seul celui qui l'a changé le connaît ; sinon, réinstaller Argo CD est le plus simple : `kubectl delete namespace argocd`, puis `cluster-create` sur `bootstrap`.

**Si ça bloque :** `No resources found in argocd namespace` → cluster créé avant l'ajout : `cluster-create` sur `bootstrap` (2 à 3 min). Pods `Unknown` le matin → le cluster redémarre, attendre une minute. `argocd login` muet → prendre une **INTERNAL-IP**, pas l'IP publique.

### Exercice 2 : connecter le dépôt et synchroniser

**Étape 1 : décrire son environnement**

```bash
cd ~/gitops                                   # récupéré à l'étape 0
git switch main
git branch --show-current                     # main
git config user.name                          # vide ? reprendre l'étape 1 de l'Atelier 01
mkdir -p envs/testeur
micro envs/testeur/values.yaml
```

Contenu attendu ([solution/values.yaml](solution/values.yaml)) :

```yaml
imagePullSecrets:
  - name: gitlab-registry            # le secret créé à l'étape 0
api:
  replicas: 2
  image:
    repo: registry.44-217-239-104.sslip.io/padel365/padel365/api
    tag: "1.4.0"                     # entre guillemets : sinon YAML lit un nombre
web:
  image:
    repo: registry.44-217-239-104.sslip.io/padel365/padel365/web
    tag: "1.4.0"
  service:
    type: NodePort
    nodePort: 30365                  # le frontend sur le port 30365 de chaque nœud
```

```bash
git add envs/testeur                         # uniquement son dossier
git commit -m "env(testeur): padel365 1.4.0"
git pull --rebase                             # intègre d'abord les commits des collègues
git push
```

*Explication :* on ne recopie pas tout le `values.yaml` du chart : on n'écrit que **ce qui change** pour cet environnement, avec la même hiérarchie de clés. Un dossier par stagiaire : tout le monde pousse sur `main` sans se gêner, d'où le `git pull --rebase` avant chaque `push`. Attendu : `1 file changed`.

**Étape 2 : connecter le dépôt**

```bash
read -s JETON                                 # si JETON n'est plus défini
argocd repo add "$GITLAB_URL/padel365/gitops.git" --username testeur --password "$JETON"
argocd repo list                              # STATUS : Successful
```

*Explication :* le dépôt est privé. Argo CD range ces identifiants dans un Secret du namespace `argocd` et s'en sert pour **tirer** le dépôt : c'est lui qui va chercher les changements, personne ne pousse vers le cluster.

**Étape 3 : créer l'application** ([solution/application.yaml](solution/application.yaml))

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: padel365-testeur
  namespace: argocd                      # l'objet Application vit chez Argo CD…
spec:
  project: default
  source:
    repoURL: https://gitlab.44-217-239-104.sslip.io/padel365/gitops.git
    targetRevision: main                 # la branche suivie
    path: charts/padel365                # le dossier du chart dans le dépôt
    helm:
      valueFiles:
        - ../../envs/testeur/values.yaml   # relatif au chart : deux niveaux plus haut
  destination:
    server: https://kubernetes.default.svc  # le cluster où tourne Argo CD
    namespace: padel365-dev              # … l'application, elle, est déployée ici
```

```bash
kubectl apply -f ~/application.yaml
argocd app get padel365-testeur              # vide ? attendre 10 s et relancer
```

1. `Sync Status: OutOfSync`, `Health Status: Missing`. Git décrit des objets qui **n'existent pas encore** dans le cluster : il y a un écart (OutOfSync), et les objets manquent (Missing).
2. **Sept** objets : 1 Secret (`padel365-db`), 3 Services (`api`, `db`, `web`), 2 Deployments (`api`, `web`), 1 StatefulSet (`db`).
3. **Non.** La politique est `Manual` : Argo CD **constate** l'écart, mais attend un ordre pour le combler.

**Étape 4 : synchroniser** (commandes données dans l'énoncé)

```bash
argocd app sync padel365-testeur                                 # applique Git au cluster
argocd app wait padel365-testeur --health --timeout 240          # attend Healthy, 4 min au plus
kubectl get pods -n padel365-dev                                  # 4 pods Running : 2 api, 1 web, 1 db
curl http://$NOEUD:30365/api/version                              # "commit":"1.4.0"
```

*Explication :* `sync` fait l'équivalent d'un `helm upgrade`, mais **depuis Git** ; `wait --health` rend la main quand les pods sont prêts. Dans l'interface web, l'arbre relie chaque Deployment à son ReplicaSet puis à ses pods.

**Si ça bloque :** `ImagePullBackOff` → adresse du registre, tag ou secret `gitlab-registry` faux (`kubectl describe pod -n padel365-dev <pod>`). `ComparisonError` → chemin `valueFiles` faux, ou `envs/testeur` pas poussé.

### Exercice 3 : observer la réconciliation

**Étape 1 : provoquer une dérive** (commandes données dans l'énoncé)

```bash
kubectl scale deploy/padel365-api -n padel365-dev --replicas=5   # modification HORS de Git
argocd app get padel365-testeur                                  # OutOfSync
argocd app diff padel365-testeur                                 # < replicas: 5 (cluster) / > replicas: 2 (Git)
```

1. `OutOfSync` ; **non**, rien n'est corrigé : l'automatisation n'est pas activée.
2. Dans Git : **2** (ligne `>`) ; dans le cluster : **5** (ligne `<`). C'est une **dérive** : le cluster ne correspond plus à ce qui est écrit.

**Étape 2 : activer l'automatisation** (commandes données dans l'énoncé)

```bash
argocd app set padel365-testeur --sync-policy automated --self-heal --auto-prune
kubectl get deploy padel365-api -n padel365-dev                   # revient à 2/2
kubectl delete deploy padel365-web -n padel365-dev                # on supprime le frontend…
kubectl get deploy -n padel365-dev                                # … il revient (âge : quelques secondes)
```

| Option | Rôle |
| :--- | :--- |
| `--sync-policy automated` | applique Git sans attendre d'ordre |
| `--self-heal` | annule les modifications faites à la main (dérives) |
| `--auto-prune` | supprime du cluster ce qui a disparu de Git |

1. **Deux** répliques, remises par **Argo CD** : Git dit 2. La réparation prend jusqu'à une minute (rejeu du 7 décembre 2026 : encore `3/5` après 20 s, `2/2` peu après) : faire relancer la commande, ne pas conclure trop tôt.
2. Sa modification sera **annulée** en quelques secondes. Il doit passer par un **commit** (relu, tracé), ou suspendre volontairement l'automatisation le temps de l'urgence.

### Pour aller plus loin (facultatif) : déployer et revenir en arrière par Git

**Étape 1 : déployer la 1.4.1** (commandes à trouver)

```bash
cd ~/gitops
micro envs/testeur/values.yaml                       # tag: "1.4.0" -> "1.4.1" (api ET web)
git commit -am "deploy(testeur): padel365 1.4.1"
git pull --rebase
git push
argocd app get padel365-testeur --refresh            # relit Git tout de suite (sinon : toutes les 3 min)
argocd app wait padel365-testeur --sync --health --timeout 240
curl http://$NOEUD:30365/api/version                  # "commit":"1.4.1"
argocd app history padel365-testeur                  # deux déploiements
```

*Explication :* **déployer = committer.** Personne ne tape `kubectl` ni `helm` : Argo CD voit le nouveau commit et l'applique. Le champ `version` reste `1.4.0` (il vient du `pom.xml`) ; c'est `commit` qui change.

**Étape 2 : revenir en arrière**

```bash
git log --oneline -3                                  # repérer le commit « deploy(testeur): padel365 1.4.1 »
git revert --no-edit <id du commit>                   # crée le commit inverse, sans rien effacer
git push
argocd app get padel365-testeur --refresh
curl http://$NOEUD:30365/api/version                  # "commit":"1.4.0"
argocd app rollback padel365-testeur 1               # question 1 : refusé
```

1. `rollback cannot be initiated when auto-sync is enabled`. Logique : Argo CD ramènerait aussitôt l'état décrit dans Git. En GitOps, **on revient en arrière dans Git** (`git revert`), pas dans l'outil.
2. `git log envs/testeur` : auteur, date et message de chaque déploiement et de son annulation ; `argocd app history` le confirme (3 entrées). L'historique Git **est** le journal des déploiements.
3. Elle **écrit le nouveau tag dans le dépôt GitOps** et pousse (commit automatique). Avantage : Jenkins n'a **aucun accès au cluster** ; une compromission de Jenkins ne donne pas la production (elle donne l'écriture dans Git, d'où la revue par Merge Request pour la production).

**Repartir de zéro :** encadré « 🔄 Repartez de zéro » de l'étape 0 de l'énoncé : `kubectl -n argocd delete application padel365-<prenom> --ignore-not-found`, `kubectl delete namespace padel365-dev --ignore-not-found` (pods, base, volume et secret partent avec), `kubectl -n argocd delete secret -l argocd.argoproj.io/secret-type=repository` (le dépôt déclaré est un Secret étiqueté ; pas besoin d'être connecté à Argo CD), puis, à partir d'une **copie neuve** du dépôt (`rm -rf ~/gitops ~/application.yaml`, `git clone`), `git rm -r envs/<prenom>` / commit / push, et `rm -rf ~/gitops`. La copie neuve évite le blocage de `git pull --rebase` quand l'ancienne copie contient des modifications non commitées (testé le 8 décembre 2026 avec `testeur` : clone, rm, commit, push, codes 0). Testé le 8 décembre 2026 : suppression effective, et un second passage est sans effet (code 0). L'ancienne version (`argocd repo rm`) répondait `permission denied` quand le dépôt était absent **ou** quand la session `argocd login` avait expiré (24 h) : remplacée le 8 décembre 2026 par la commande `kubectl`, vérifiée sur un dépôt réellement déclaré (supprimé, `argocd repo list` vide) et sans dépôt (`No resources found`, code 0). Argo CD lui-même n'est pas touché.

## Testé

**Rejoué de bout en bout le 8 décembre 2026, version actuelle de l'énoncé** (compte `testeur` ; blocs de commandes extraits de l'énoncé tels quels, seuls substitués : prénom, identifiant, jeton, adresse du nœud ; `values.yaml` et `application.yaml` = fichiers de [solution/](solution/) ; commandes « à trouver » = celles de ce corrigé) :

| Partie | Résultat |
| :--- | :--- |
| Avant de commencer | `kubectl get crd` : `applications`, `applicationsets`, `appprojects.argoproj.io` |
| Étape 0 | namespace et secret créés, dépôt cloné, `git switch main`, `main` affiché |
| Ex. 1 | 7 pods `argocd` `Running`, `argocd-server` `NodePort 443:30443`, `argocd login` réussi |
| Ex. 2, étapes 1-2 | `envs/testeur` poussé sur `main` (`git push origin main`), `repo add` → `Successful` |
| Ex. 2, étape 3 | `OutOfSync` / `Missing` (vide les premières secondes) |
| Ex. 2, étape 4 | `Synced` / `Healthy`, 4 pods, `"commit":"1.4.0"` |
| Ex. 3 | dérive `< replicas: 5` / `> replicas: 2` ; réparation : `2/2`, site recréé en 20 s |
| Pour aller plus loin | `"commit":"1.4.1"`, puis `git revert` → `"commit":"1.4.0"` ; `rollback` refusé ; historique ID 0, 1, 2 |
| Repartez de zéro | Application, namespace, dépôt déclaré supprimés ; copie neuve, `envs/testeur` retiré de `main` ; plus rien à la vérification |

**En résumé :** l'énoncé actuel fonctionne tel quel, de l'étape 0 à la remise à zéro.

**Rejoué de bout en bout le 7 décembre 2026, après les modifications** (compte `testeur`, usine réelle, cluster kubeadm 1.30.14, Argo CD 3.6.1 préinstallé par `create-cluster.sh`, fichiers [solution/](solution/) tels quels) : secret `gitlab-registry` ; 7 pods `argocd` ; `argocd login` sur l'INTERNAL-IP de `k8s-control` ; commit `env(testeur)` poussé sur `main` du dépôt gitops ; `repo add` `Successful` ; application `Manual`, `OutOfSync`/`Missing`, 7 objets ; `sync` puis `wait --health` : `Synced`/`Healthy`, 4 pods `Running`, `/api/version` → `"commit":"1.4.0"` ; dérive à 5 répliques : `OutOfSync`, `diff` `< replicas: 5` / `> replicas: 2` ; automatisation : API revenue à `2/2` (encore `3/5` à 20 s), frontend supprimé recréé en moins de 20 s ; commit 1.4.1 : `"commit":"1.4.1"`, historique à 2 entrées ; `git revert` : `"commit":"1.4.0"`, historique à 3 entrées (ID 0, 1, 2) ; `argocd app rollback` refusé (`rollback cannot be initiated when auto-sync is enabled`, code 20) ; nettoyage : application, PVC, dépôt et `envs/testeur` supprimés.

Scénario joué sur Kubernetes 1.30 (Minikube), Argo CD 3.6.1 et son CLI, dépôt privé Gitea : connexion, synchronisation, dérive (5 → 2 répliques), recréation du frontend, passage 1.4.0 → 1.4.1 et `git revert`, refus du `rollback`, suppression (le PVC `data-padel365-db-0` subsiste).

**Rejoué sur AWS Academy le 5 décembre 2026** (compte `adam`, usine réelle, cluster kubeadm 1.30.14, Argo CD 3.6.1) : installation, `argocd login`, `repo add` (`Successful`), application `OutOfSync`/`Missing` puis `Synced`/`Healthy`, dérive 5 → 2, frontend recréé, 1.4.1 (`"commit":"1.4.1"`) puis `git revert` (`"commit":"1.4.0"`), `rollback` refusé (`rollback cannot be initiated when auto-sync is enabled`).

<div class="admonition danger" markdown>
<p class="admonition-title"><strong>À vérifier avant la session : droit de push sur <code>gitops/main</code></strong></p>

Le 4 décembre 2026, `main` du projet `padel365/gitops` était protégée en **Maintainers** au lieu de **Developers** : le `git push` des stagiaires (exercice 2, étape 1) est refusé (`pre-receive hook declined`) et tout l'atelier est bloqué. Le test a été mené sur une branche `env-adam`. `preparer-gitlab.sh` vérifie désormais le droit appliqué. Pour corriger une usine existante, sur `usine-gitlab` :

```bash
# Jeton root de préparation et adresse de l'API
ROOT="PRIVATE-TOKEN: $(sudo cat /opt/usine/.jeton-root)"; API="https://$(sudo sed -n 's/^GITLAB_HOST=//p' /opt/usine/.env)/api/v4"
# Retire la protection actuelle de main
curl -s -H "$ROOT" -X DELETE "$API/projects/padel365%2Fgitops/protected_branches/main"
# Protège main : push par les Developers (30), fusion par les Maintainers (40)
curl -s -H "$ROOT" -H "Content-Type: application/json" -X POST "$API/projects/padel365%2Fgitops/protected_branches" -d '{"name":"main","push_access_level":30,"merge_access_level":40}'
```

La réponse doit contenir `"access_level":30` sous `push_access_levels`.

</div>

**Installation par le script (7 décembre 2026)**, cluster kubeadm 1.30.14 sur AWS : namespace `argocd` supprimé puis `install-argocd.sh` relancé : 36 s, 7 pods `Running`, `argocd-server` en `NodePort` `443:30443` ; seconde exécution : `Argo CD deja installe.` ; `argocd login` sur une INTERNAL-IP : `'admin:login' logged in successfully`.

**Non testé** : GitLab et registre de l'usine (secret `gitlab-registry`), cluster kubeadm sur AWS, écrans de l'interface web.

## Points de vigilance

* Deux contrôleurs pour une même application : la release Helm de l'Atelier 03 doit disparaître (étape 0), sinon conflit de propriété et NodePort 30365 déjà pris.
* Push refusé : faire `git pull --rebase`, jamais `--force`.
* Argo CD stocke le jeton du stagiaire dans un Secret du namespace `argocd`.
