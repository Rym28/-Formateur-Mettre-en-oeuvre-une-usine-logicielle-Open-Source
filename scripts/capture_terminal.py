#!/usr/bin/env python3
"""Rend une session de terminal en image PNG, au style des captures des ateliers.

Usage : python scripts/capture_terminal.py session.txt sortie.png [--titre "Terminal bootstrap"]

Format de session.txt (UTF-8) :
    $ ~/padel365 | docker images padel365/api      <- commande : dossier courant | commande
    IMAGE        ID   ...                          <- sortie, recopiée telle quelle
    {g}texte vert{/}  {r}rouge{/}  {y}jaune{/}  {b}bleu{/}  {c}cyan{/}  {m}magenta{/}  {d}gris{/}  {B}gras{/}
    ...                                            <- une ligne « ... » marque une sortie abrégée

Les sorties doivent venir d'une exécution réelle : on ne fabrique pas de résultat.
Navigateur : Microsoft Edge ou Google Chrome (comme scripts/build_lab_pdfs.py), Pillow pour le rognage.
"""
from __future__ import annotations

import argparse
import html
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageChops

NAVIGATEURS = [
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
]
COULEURS = {"g": "#a6e3a1", "r": "#f38ba8", "y": "#f9e2af", "b": "#89b4fa", "c": "#89dceb",
            "m": "#cba6f7", "d": "#7f849c", "B": None}

GABARIT = """<!doctype html><html><head><meta charset="utf-8"><style>
body {{ margin:0; background:#ffffff; }}
.fenetre {{ margin:0; width:{largeur}px; background:#1e1e2e; border-radius:10px; overflow:hidden;
  font-family:"Cascadia Mono","Consolas",monospace; font-size:14px; line-height:1.45; color:#cdd6f4; }}
.barre {{ background:#2a2a3c; height:34px; display:flex; align-items:center; padding:0 12px; gap:8px; }}
.point {{ width:12px; height:12px; border-radius:50%; display:inline-block; }}
.titre {{ font-family:"Segoe UI",sans-serif; font-size:13px; color:#cdd6f4; margin-left:10px; }}
pre {{ margin:0; padding:14px 16px 16px; white-space:pre-wrap; word-break:break-all; font:inherit; }}
.invite {{ color:#89b4fa; }} .cmd {{ color:#ffffff; font-weight:bold; }}
</style></head><body><div class="fenetre"><div class="barre">
<span class="point" style="background:#f38ba8"></span><span class="point" style="background:#f9e2af"></span>
<span class="point" style="background:#a6e3a1"></span><span class="titre">{titre}</span></div>
<pre>{contenu}</pre></div></body></html>"""


def colorer(ligne: str) -> str:
    """Échappe le HTML puis traduit les balises {g}…{/}."""
    morceaux = re.split(r"(\{[grybcmdB]\}|\{/\})", ligne)
    sortie, ouvert = [], 0
    for m in morceaux:
        if re.fullmatch(r"\{[grybcmdB]\}", m):
            c = COULEURS[m[1]]
            sortie.append('<span style="font-weight:bold">' if c is None else f'<span style="color:{c}">')
            ouvert += 1
        elif m == "{/}" and ouvert:
            sortie.append("</span>")
            ouvert -= 1
        else:
            sortie.append(html.escape(m))
    return "".join(sortie) + "</span>" * ouvert


def rendre(session: str, hote: str) -> str:
    lignes = []
    for ligne in session.rstrip("\n").split("\n"):
        if ligne.startswith("$ "):
            dossier, _, commande = ligne[2:].partition(" | ")
            lignes.append(f'<span class="invite">ubuntu@{hote}:{html.escape(dossier)}$</span> '
                          f'<span class="cmd">{html.escape(commande)}</span>')
        else:
            lignes.append(colorer(ligne))
    return "\n".join(lignes)


def navigateur() -> str:
    for p in NAVIGATEURS:
        if Path(p).exists():
            return p
    for nom in ("msedge", "google-chrome", "chromium", "chrome"):
        if shutil.which(nom):
            return shutil.which(nom)
    sys.exit("Aucun navigateur Chromium trouvé (Edge ou Chrome).")


def main() -> None:
    a = argparse.ArgumentParser()
    a.add_argument("session"); a.add_argument("sortie")
    a.add_argument("--titre", default="Terminal bootstrap")
    a.add_argument("--hote", default="bootstrap")
    a.add_argument("--largeur", type=int, default=980)
    o = a.parse_args()
    contenu = rendre(Path(o.session).read_text(encoding="utf-8"), o.hote)
    page = GABARIT.format(largeur=o.largeur, titre=html.escape(o.titre), contenu=contenu)
    with tempfile.TemporaryDirectory() as tmp:
        f = Path(tmp) / "t.html"; f.write_text(page, encoding="utf-8")
        brut = Path(tmp) / "t.png"
        subprocess.run([navigateur(), "--headless=new", "--disable-gpu", "--hide-scrollbars",
                        f"--user-data-dir={Path(tmp) / 'profil'}", "--force-device-scale-factor=2",
                        f"--window-size={o.largeur},4000", f"--screenshot={brut}", f.as_uri()],
                       check=True, capture_output=True, timeout=120)
        img = Image.open(brut).convert("RGB")
        fond = Image.new("RGB", img.size, (255, 255, 255))
        boite = ImageChops.difference(img, fond).getbbox()
        img.crop(boite).save(o.sortie, optimize=True)
    print(f"{o.sortie} écrit")


if __name__ == "__main__":
    main()
