# Corrigé formateur — Atelier 06 : GitOps avec Argo CD

> Confidentiel. Chapitre 7 du programme MG7080, objectif 6. Durée : 40 min. Version **guidée** : mêmes objectifs que les mises en situation du programme (connecter Argo CD au dépôt, déclencher une synchronisation, observer la réconciliation), mais **tout est donné** : les deux fichiers YAML sont écrits par une commande (`cat > … <<EOF`), qui remplace d'elle-même `$REGISTRE`, `$GITLAB_URL` et `$PRENOM`. Aucune partie facultative.

## Quand choisir 06 plutôt que 06 bis

| Groupe | Atelier |
| :--- | :--- |
| non-développeurs, groupe en retard, ou peu de temps | **06** : on lance et on observe |
| groupe à l'aise, temps disponible | **[06 bis](../06-bis-GitOps-ArgoCD-complet/README.md)** : le stagiaire écrit `values.yaml` et `application.yaml` à partir d'un tableau |

**En résumé :** 06 garde les trois notions du programme et enlève l'écriture des fichiers.

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 10 min | Étape 0 : prénom, namespace, secret, dépôt GitOps sur `main`, connexion `argocd` |
| 10 min | Exercice 1 : fichier de valeurs écrit et poussé, `argocd repo add` |
| 10 min | Exercice 2 : Application, `OutOfSync`, `sync`, `Synced`/`Healthy` |
| 10 min | Exercice 3 : dérive, réparation automatique, nettoyage |

## Réponses

1. Dans `envs/<prenom>/values.yaml`, sur la branche **`main`** du dépôt `padel365/gitops`, sur GitLab.
2. **Argo CD** : c'est lui qui lit le dépôt (avec les identifiants donnés par `argocd repo add`) ; personne ne pousse vers le cluster.
3. **Non** : l'Application était `OutOfSync` / `Missing`, et aucun objet n'existait encore dans `padel365-dev`.
   *Comment Argo CD voit l'écart :* il lit régulièrement le dépôt Git (toutes les 3 minutes par défaut, ou tout de suite si on clique sur **Refresh**). Il calcule les objets que le chart et `envs/<prenom>/values.yaml` décrivent (l'état **voulu**), puis interroge l'API Kubernetes pour savoir ce qui existe réellement dans le namespace (l'état **réel**). Il compare les deux, objet par objet. Ici, les 7 objets décrits dans Git sont absents du cluster : chacun est `Missing`, et l'Application est `OutOfSync`.
   *Pourquoi il ne fait rien :* la synchronisation est manuelle au départ. Argo CD constate l'écart et l'affiche, mais il n'applique rien tant qu'on ne lance pas `argocd app sync` (ou **Sync** dans l'interface). C'est l'option `--sync-policy automated`, activée plus loin, qui le fera corriger seul.
4. **Ni l'un ni l'autre** : c'est Argo CD qui a appliqué le chart, à partir de Git. Le stagiaire n'a écrit que dans Git.
5. **Deux** : Argo CD les a remises, d'après Git (`replicas: 2`), grâce à `--self-heal`. Compter jusqu'à une minute.
6. Sa modification sera **annulée** en quelques secondes. Il doit passer par un **commit** dans `envs/<prenom>/values.yaml` (relu, tracé), ou suspendre volontairement l'automatisation.

## Points de vigilance

* Les variables `PRENOM`, `NOEUD` et `JETON` disparaissent avec le terminal : les redonner (encadré « Nouveau terminal ? »).
* `cat > … <<EOF` : le stagiaire doit copier **tout le bloc**, jusqu'à la ligne `EOF` comprise, sinon le terminal attend la suite (`>`). `Ctrl+C` pour annuler et recommencer.
* `git commit` répond `nothing to commit` si le même fichier existait déjà (stagiaire qui recommence sans avoir nettoyé) : sans conséquence, la suite fonctionne.

## Testé

**Rejoué une seconde fois le 8 décembre 2026, blocs extraits de l'énoncé tels quels** (compte `testeur`, seules substitutions : prénom, identifiant, jeton, adresse du nœud) : étape 0 rejouée deux fois sans dommage (`already exists`, `nothing to commit`, dépôt déjà déclaré) ; `argocd app get` vide juste après la création, puis `OutOfSync` / `Missing` 5 s plus tard (consigne « attendez 10 secondes » justifiée) ; interface web : `…/applications` montre la tuile `OutOfSync` / `Missing`, `…/applications/argocd/padel365-testeur` montre `OutOfSync`, 7 objets, filtre « OutOfSync 7 » ; après `sync` : `Synced` / `Healthy` dans le terminal et dans l'interface (`Synced 7`), 4 pods (un pod d'API `RESTARTS 1`, démarré avant la base : ajouté à l'énoncé) ; dérive et réparation automatique conformes ; nettoyage de l'énoncé : plus d'Application, plus de namespace, plus de dépôt déclaré, `envs/testeur` retiré de `main`.

**Rejoué de bout en bout le 8 décembre 2026** (compte `testeur`, usine réelle, cluster kubeadm 1.30.14, Argo CD 3.6.1 préinstallé, commandes de l'énoncé) : fichier de valeurs écrit avec l'adresse réelle du registre ; `argocd repo add` → `Successful` ; Application écrite avec l'adresse GitLab et le prénom ; `OutOfSync` / `Missing`, 7 objets ; `sync` puis `wait --health` : `Synced` / `Healthy`, 4 pods `Running`, `"commit":"1.4.0"` ; dérive à 5 → `OutOfSync`, `diff` `< replicas: 5` / `> replicas: 2` ; automatisation : API à `2/2` après une minute, site supprimé recréé en 20 s ; nettoyage de l'énoncé : Application, namespace, dépôt Argo CD et `envs/testeur` supprimés (push code 0).
