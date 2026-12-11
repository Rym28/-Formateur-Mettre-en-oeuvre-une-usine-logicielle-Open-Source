#!/usr/bin/env python3
"""Publie les corrigés des ateliers guidés sur le site (docs/corrections/) et en PDF.

Usage : python scripts/publier_corriges.py           # pages + PDF
        python scripts/publier_corriges.py --sans-pdf

Source : corrections/NN-*/README.md (+ dossier solution/ joint en annexe).
Ne sont publiés que les ateliers suivis par les stagiaires (01 à 08 et 03 bis allégé) :
jamais l'Atelier 00 (usine, comptes) ni les versions bis complètes (04 à 08 bis, réservées au formateur).
Les sections réservées au formateur (minutage, préparation de l'usine, journaux de tests…) sont retirées.

Sorties : docs/corrections/<nn-nom>.md, docs/corrections/img/, docs/telechargements/corriges/Corrige-NN-<nom>.pdf
"""
from __future__ import annotations

import re
import shutil
import sys
import tempfile
from pathlib import Path

ICI = Path(__file__).resolve().parent
RACINE = ICI.parent
sys.path.insert(0, str(ICI))
sys.dont_write_bytecode = True
import build_lab_pdfs as b  # noqa: E402

sys.stdout.reconfigure(encoding="utf-8")
COR = RACINE / "corrections"
DOCS = RACINE / "docs" / "corrections"
PDF = RACINE / "docs" / "telechargements" / "corriges"
PUBLIES = re.compile(r"^(0[1-8]-(?!bis-)|03-bis-)")          # 01 à 08 guidés + 03 bis allégé
PRIVES = re.compile(r"^(00-|0[4-8]-bis-)")
# Sections (titres de niveau 2) réservées au formateur
RETIRER = re.compile(r"^## (Déroulé|Préparation|Testé|Rejoué|Repris d|Quand choisir|Différences avec|Modifications de Padel365|Solutions$)")
LANGUES = {".yaml": "yaml", ".yml": "yaml", ".tf": "hcl", ".tfvars": "hcl", ".promql": "text"}
ANCRE = "annexe-fichiers-de-la-solution"


def page(dossier: str) -> str:
    return dossier.lower() + ".md"


def sections_publiques(texte: str) -> str:
    """Retire les sections ## réservées au formateur (en ignorant les # des blocs de code)."""
    garde, code, ignorer = [], False, False
    for ligne in texte.splitlines():
        if ligne.lstrip().startswith(("```", "~~~")):
            code = not code
        elif not code and ligne.startswith("## "):
            ignorer = bool(RETIRER.match(ligne))
        if not ignorer:
            garde.append(ligne)
    return "\n".join(garde)


def notes_formateur(texte: str) -> str:
    """Retire les journaux de rejeu (« **Jouée le… », « **Rejouée… ») et les renvois aux versions bis complètes."""
    texte = re.sub(r" ?\*\*(Jouée|Rejou|Version allégée rejouée|Version guidée rejouée)[^\n]*", "", texte)
    return re.sub(r" ?\([^()\n]*\b0[4-7] bis\b[^()\n]*\)", "", texte)


def entete(texte: str, dossier: str) -> str:
    texte = re.sub(r"^# Corrigé formateur\s*[—-]\s*", "# Corrigé — ", texte, count=1, flags=re.M)

    def bandeau(m: re.Match) -> str:
        ch = re.search(r"Chapitre (\d+)", m[0])
        ob = re.search(r"objectif (\d+)", m[0])
        ref = f" Chapitre {ch[1]} du programme MG7080, objectif {ob[1]}." if ch and ob else ""
        return f"> Corrigé de l'[énoncé de l'atelier](../labs/{page(dossier)}).{ref}"

    return re.sub(r"^> Confidentiel.*$", bandeau, texte, count=1, flags=re.M)


def liens(texte: str, dossier: str) -> str:
    # Fichiers de la solution : renvoi vers l'annexe de la page (de cette page ou d'une autre)
    texte = re.sub(r"\]\(solution/[^)]*\)", f"](#{ANCRE})", texte)
    texte = re.sub(r"\]\(\.\./(\d\d-[^/)]+)/solution/[^)]*\)",
                   lambda m: f"]({page(m[1])}#{ANCRE})" if PUBLIES.match(m[1]) else "](#retire)", texte)
    # Énoncés : ../../labs/NN-x/README.md → page de l'énoncé
    texte = re.sub(r"\]\(\.\./\.\./labs/(\d\d-[^/)]+)/README\.md(#[^)]*)?\)",
                   lambda m: f"](../labs/{page(m[1])}{m[2] or ''})", texte)
    # Autres corrigés publiés
    texte = re.sub(r"\]\(\.\./(\d\d-[^/)]+)/README\.md(#[^)]*)?\)",
                   lambda m: f"]({page(m[1])}{m[2] or ''})" if PUBLIES.match(m[1]) else "](#retire)", texte)
    # Tout autre lien relatif (depart/, usine, versions bis…) : texte seul
    texte = re.sub(r"\[([^\]]+)\]\((?!https?:|mailto:|#|img/|\.\./labs/|[0-9][0-9]-[a-z0-9-]+\.md)[^)]*\)", r"\1", texte)
    texte = re.sub(r"\[([^\]]+)\]\(#retire\)", r"\1", texte)  # liens neutralisés plus haut
    return texte


def aerer(texte: str) -> str:
    """Python-Markdown veut une ligne vide avant une liste collée à un paragraphe."""
    res, code, item = [], False, re.compile(r"(\d+\.|[*-])\s")
    for ligne in texte.splitlines():
        if ligne.lstrip().startswith("```"):
            code = not code
        elif not code and item.match(ligne) and res and res[-1].strip() and not item.match(res[-1]) and not res[-1].startswith((" ", "\t")):
            res.append("")
        res.append(ligne)
    return "\n".join(res)


def annexe(dossier: Path) -> str:
    sol = dossier / "solution"
    if not sol.is_dir():
        return ""
    t = "\n\n## Annexe : fichiers de la solution\n"
    for f in sorted(p for p in sol.rglob("*") if p.is_file()):
        lang = "groovy" if f.name == "Jenkinsfile" else LANGUES.get(f.suffix, "text")
        t += f"\n### `{f.relative_to(dossier).as_posix()}`\n\n````{lang}\n{f.read_text(encoding='utf-8').rstrip()}\n````\n"
    return t


def titre(texte: str) -> str:
    m = re.search(r"^# Corrigé — (.+)$", texte, re.M)
    return m[1].strip() if m else ""


def vider(dossier: Path) -> None:
    """Vide un dossier de sortie sans le supprimer (il peut être ouvert ailleurs)."""
    dossier.mkdir(parents=True, exist_ok=True)
    for p in dossier.iterdir():
        shutil.rmtree(p) if p.is_dir() else p.unlink()


def main() -> int:
    avec_pdf = "--sans-pdf" not in sys.argv
    dossiers = [d for d in sorted(COR.iterdir(), key=lambda d: (d.name[:2], "-bis-" in d.name)) if d.is_dir() and PUBLIES.match(d.name) and not PRIVES.match(d.name)]
    vider(DOCS)
    (DOCS / "img").mkdir(parents=True, exist_ok=True)
    if avec_pdf:
        vider(PDF)
        b.PAGE = re.sub(r'<div class="meta">.*?</div>',
                        '<div class="meta">Formation MG7080 : DevOps, mettre en oeuvre une usine logicielle Open Source · Fil rouge <em>Padel365</em> · Corrigé</div>',
                        b.PAGE)
        b.CSS += "\npre, .highlight { break-inside: auto; }\n"
        nav = b.find_browser()
    lignes = []
    for d in dossiers:
        texte = (d / "README.md").read_text(encoding="utf-8")
        texte = sections_publiques(texte)
        texte = notes_formateur(entete(texte, d.name))
        texte = liens(texte, d.name)
        texte = aerer(texte).rstrip() + annexe(d) + "\n"
        (DOCS / page(d.name)).write_text(texte, encoding="utf-8", newline="\n")
        for img in sorted((d / "img").glob("*")) if (d / "img").is_dir() else []:
            shutil.copyfile(img, DOCS / "img" / img.name)
        num = d.name[:2] + (" bis" if "-bis-" in d.name else "")
        nom_pdf = f"Corrige-{d.name[:2]}{'-bis' if '-bis-' in d.name else ''}-{b.slug(re.sub(r'^bis-', '', d.name[3:]))}.pdf"
        lignes.append((num, titre(texte), page(d.name), nom_pdf))
        print("→", f"docs/corrections/{page(d.name)}")
        if avec_pdf:
            with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
                (Path(tmp) / "README.md").write_text(texte, encoding="utf-8")
                if (d / "img").is_dir():
                    shutil.copytree(d / "img", Path(tmp) / "img")
                html = Path(tmp) / "corrige.html"
                corps = re.sub(r"<td.*?</td>", lambda m: m[0].replace(r"\|", "|"), b.render_html(Path(tmp)), flags=re.S)
                html.write_text(corps, encoding="utf-8")
                b.print_pdf(nav, html, PDF / nom_pdf, wait_js=False)
            print("→", f"docs/telechargements/corriges/{nom_pdf}")
    index = ["# Corrigés des ateliers", "",
             "Chaque corrigé reprend l'atelier exercice par exercice : commandes, résultats attendus, réponses aux questions et erreurs fréquentes. "
             "Les fichiers complets de la solution sont joints en annexe de la page. Chaque corrigé existe aussi en PDF.", "",
             "| Atelier | Corrigé en ligne | PDF |", "| :---: | :--- | :---: |"]
    for num, t, p, f in lignes:
        t = re.sub(r"^Atelier [0-9]+( bis)?\s*:\s*", "", t)
        index.append(f"| {num} | [{t}]({p}) | [Télécharger](../telechargements/corriges/{f}) |")
    index += ["", "**En résumé :** un corrigé en ligne et un PDF par atelier ; essayez d'abord seul, puis comparez avec le corrigé.", ""]
    (DOCS / "index.md").write_text("\n".join(index), encoding="utf-8", newline="\n")
    print(f"{len(lignes)} corrigé(s) publié(s).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
