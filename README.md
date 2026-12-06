# DevOps - Mettre en oeuvre une usine logicielle Open Source (MG7080)

> **Formatrice :** Rym Regaieg
> **Application fil rouge :** *Padel365* (React + Nginx, Spring Boot 4 / Java 21, PostgreSQL 17)

---

## Support en ligne

Tout le contenu de la formation est publié sur le site :
**<https://rym28.github.io/devops-mettre-en-oeuvre-une-usine-logicielle-open-source/>**

* [Support de cours](https://rym28.github.io/devops-mettre-en-oeuvre-une-usine-logicielle-open-source/support-cours/)
* Ateliers pratiques (énoncés pas à pas, réalisés sur AWS Academy depuis CloudShell et l'instance `bootstrap`)

---

## Contenu du dépôt

| Dossier | Contenu |
| :--- | :--- |
| `labs/` | Les ateliers : énoncés (`README.md`), scripts d'installation et Terraform du cluster (atelier 00) |
| `docs/` | Sources du site de formation (MkDocs) |

### Ateliers

| # | Atelier |
| :---: | :--- |
| 00 | Préparer l'environnement : `bootstrap`, cluster et usine logicielle |
| 01 | Workflow collaboratif avec Git |
| 02 | Conteneuriser Padel365 avec Docker |
| 03 | Orchestration de conteneurs avec Kubernetes et Helm |
| 04 | Intégration continue avec Jenkins et Pipeline as Code |
| 05 | Infrastructure as Code avec OpenTofu et Ansible |
| 06 | Déploiement continu GitOps avec Argo CD |
| 07 | DevSecOps : qualité et sécurité dans le pipeline |
| 08 | Observabilité avec Prometheus et Grafana |

---

## Consulter le site en local (facultatif)

```bash
pip install mkdocs-material pymdown-extensions
python -m mkdocs serve   # http://127.0.0.1:8000
```
