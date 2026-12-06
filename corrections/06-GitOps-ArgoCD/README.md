# Corrigé formateur — Atelier 06 : GitOps avec Argo CD

> Confidentiel. Chapitre 7 du programme MG7080, objectif 6. Durée : 1 h.

## Déroulé minuté

| Durée | Séquence |
| :--- | :--- |
| 5 min | Étape 0 |
| 12 min | Exercice 1 : installation (2 à 3 min d'attente) et accès |
| 18 min | Exercice 2 : dépôt, application, première synchronisation |
| 10 min | Exercice 3 : dérive et réparation |
| 15 min | Exercice 4 : déploiement et retour arrière |

## Ce que le stagiaire doit trouver

Le stagiaire écrit lui-même ; aider en renvoyant à l'indice suivant, jamais à la solution.

* Solutions : [solution/](solution/) (jouées sur un vrai Argo CD, avec un dépôt Git de test et des images préchargées, sans registre).
* Commandes : `argocd app sync` ; `argocd app wait … --health --timeout 240` ; `kubectl scale deploy/padel365-api -n padel365-dev --replicas=5` ; `argocd app diff` ; `argocd app set … --sync-policy automated --self-heal --auto-prune` ; `argocd app get … --refresh` ; `git revert --no-edit <commit>`.

## Préparation

1. Créer le projet `padel365/gitops` sur le GitLab de l'usine et y pousser `charts/` de Padel365 sur `main`.
2. Donner le rôle **Developer** aux stagiaires et autoriser les Developers à pousser sur `main` **de ce projet uniquement** : chacun n'écrit que dans `envs/<prenom>`. `preparer-gitlab.sh` (fiche 00) ne crée que le projet `padel365/padel365` : celui-ci est à créer à la main.
3. Publier les images `api` et `web` en **1.4.0** et **1.4.1** dans `<registre>/padel365/padel365/`. Les construire avec deux valeurs différentes de commit, sinon `/api/version` ne change pas (le champ `version` vient du `pom.xml` et reste `1.4.0`).
4. Jeton des stagiaires : `read_repository`, `write_repository`, `read_registry`.

## Décisions à valider

* Un dossier `envs/<prenom>` par stagiaire plutôt qu'un dépôt chacun : plus simple, au prix d'un `git pull --rebase` avant chaque push.
* L'étape Jenkins « Déployer (GitOps) » n'est que lue (question 3) : elle modifie `values-dev.yaml`, que cet atelier n'utilise pas. `values-dev.yaml` active un `ServiceMonitor`, dont la CRD n'arrive qu'à l'Atelier 08.

## Réponses

**Exercice 2, étape 3** : 1. `OutOfSync` / `Missing` : Git décrit des objets qui n'existent pas encore. 2. Sept (Secret, 3 Services, 2 Deployments, StatefulSet). 3. Non : la politique est `Manual`.

**Exercice 3, étape 1** : 1. `OutOfSync` ; non, rien n'est corrigé sans automatisation. 2. Git : 2 ; cluster : 5.

**Exercice 3, étape 2** : 1. Deux, rétablies par Argo CD. 2. Sa modification est annulée en quelques secondes ; il doit passer par un commit, ou suspendre volontairement la synchronisation automatique.

**Exercice 4** : 1. `rollback cannot be initiated when auto-sync is enabled` : sinon Argo CD ramènerait aussitôt la version décrite dans Git. 2. `git log envs/<prenom>` : auteur, date, déploiement et annulation. 3. Elle écrit les tags dans le dépôt GitOps et pousse. Jenkins ne détient aucun accès au cluster : sa compromission ne donne pas directement la production (elle donne toutefois l'écriture dans Git, d'où la revue par MR pour la production).

## Testé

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

**Non testé** : GitLab et registre de l'usine (secret `gitlab-registry`), cluster kubeadm sur AWS, écrans de l'interface web.

## Points de vigilance

* Deux contrôleurs pour une même application : la release Helm de l'Atelier 03 doit disparaître (étape 0), sinon conflit de propriété et NodePort 30365 déjà pris.
* Push refusé : faire `git pull --rebase`, jamais `--force`.
* Argo CD stocke le jeton du stagiaire dans un Secret du namespace `argocd`.
