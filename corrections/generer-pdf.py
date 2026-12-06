#!/usr/bin/env python3
"""Génère les PDF confidentiels des corrections dans corrections/pdf/ (dossier ignoré par Git).

Usage : python corrections/generer-pdf.py [00 01 …]     (sans numéro : tous les corrigés)
Le contenu du dossier solution/ de chaque atelier est joint en annexe.
"""
import re, sys, tempfile
from pathlib import Path
ICI = Path(__file__).resolve().parent
sys.path.insert(0, str(ICI.parent / "scripts"))
sys.dont_write_bytecode = True
import build_lab_pdfs as b

# Sous Windows, le navigateur garde parfois un fichier de son profil temporaire : on tolère l'échec du nettoyage
class _Tmp(tempfile.TemporaryDirectory):
    def __init__(self):
        super().__init__(ignore_cleanup_errors=True)
b.tempfile.TemporaryDirectory = _Tmp

sys.stdout.reconfigure(encoding="utf-8")
OUT = ICI / "pdf"
LANGUES = {".yaml": "yaml", ".yml": "yaml", ".tf": "hcl", ".tfvars": "hcl", ".promql": "text"}
b.PAGE = re.sub(r'<div class="meta">.*?</div>',
    '<div class="meta">Formation MG7080 : DevOps, mettre en oeuvre une usine logicielle Open Source · Fil rouge <em>Padel365</em> · <strong>CONFIDENTIEL FORMATEUR</strong></div>',
    b.PAGE)
# Les longs blocs de code peuvent continuer sur la page suivante
b.CSS += "\npre, .highlight { break-inside: auto; }\n"

def annexe(dossier):
    sol = dossier / "solution"
    if not sol.is_dir():
        return ""
    t = "\n\n## Annexe : fichiers de la solution\n"
    for f in sorted(p for p in sol.rglob("*") if p.is_file()):
        lang = "groovy" if f.name == "Jenkinsfile" else LANGUES.get(f.suffix, "text")
        t += f"\n### `{f.relative_to(dossier).as_posix()}`\n\n````{lang}\n{f.read_text(encoding='utf-8').rstrip()}\n````\n"
    return t

def aerer(texte):
    """GitHub accepte une liste collée au paragraphe précédent, Python-Markdown non : on ajoute une ligne vide."""
    res, code, item = [], False, re.compile(r"(\d+\.|[*-])\s")
    for ligne in texte.splitlines():
        if ligne.lstrip().startswith("```"):
            code = not code
        elif not code and item.match(ligne) and res and res[-1].strip() and not item.match(res[-1]) and not res[-1].startswith((" ", "	")):
            res.append("")
        res.append(ligne)
    return "\n".join(res)

def main():
    nav = next((c for c in b.BROWSER_CANDIDATES if c and "chrome" in c.lower() and Path(c).exists()), None) or b.find_browser()
    choix = [c.zfill(2) for c in sys.argv[1:]]
    for dossier in sorted(d for d in ICI.iterdir() if re.match(r"\d\d-", d.name)):
        if choix and dossier.name[:2] not in choix:
            continue
        for md in sorted(dossier.glob("*.md")):
            nom = "Relance-usine" if md.name == "LAB00-FORMATEUR.md" else b.slug(dossier.name[3:])
            pdf = OUT / f"Correction-{dossier.name[:2]}-{nom}.pdf"
            texte = aerer(md.read_text(encoding="utf-8")) + (annexe(dossier) if md.name == "README.md" else "")
            with tempfile.TemporaryDirectory() as tmp:
                # render_html lit <dossier>/README.md : copie temporaire avec l'annexe et les images
                (Path(tmp) / "README.md").write_text(texte, encoding="utf-8")
                if (dossier / "img").is_dir():
                    b.shutil.copytree(dossier / "img", Path(tmp) / "img")
                page = Path(tmp) / "correction.html"
                corps = re.sub(r"<td.*?</td>", lambda m: m[0].replace(r"\|", "|"), b.render_html(Path(tmp)), flags=re.S)
                page.write_text(corps, encoding="utf-8")
                b.print_pdf(nav, page, pdf, wait_js=False)
            print("→", pdf.relative_to(ICI.parent).as_posix())

main()
