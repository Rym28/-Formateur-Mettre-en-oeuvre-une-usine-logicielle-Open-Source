#!/usr/bin/env python3
"""Recopie chaque énoncé labs/NN-*/README.md dans docs/labs/<nn-nom>.md (miroir MkDocs).

Usage : python scripts/synchroniser_docs.py           # met à jour docs/labs/
        python scripts/synchroniser_docs.py --check   # signale les miroirs périmés, sans rien écrire

Seuls les liens diffèrent : ../NN-Nom/README.md devient nn-nom.md (la page MkDocs),
et les images de labs/NN-*/img/ sont copiées dans docs/labs/img/.
"""
from __future__ import annotations

import re
import shutil
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
LABS = RACINE / "labs"
DOCS = RACINE / "docs" / "labs"
# Versions complètes réservées au formateur : ni miroir, ni images dans docs/
PRIVES = re.compile(r"^0[45678]-bis-")


def page(dossier: str) -> str:
    """00-Installation-Cluster-CloudShell -> 00-installation-cluster-cloudshell.md"""
    return dossier.lower() + ".md"


def convertir(texte: str) -> str:
    # ](../NN-Nom/README.md#ancre) -> ](nn-nom.md#ancre)
    return re.sub(
        r"\]\(\.\./(\d\d-[^/)]+)/README\.md(#[^)]*)?\)",
        lambda m: f"]({page(m.group(1))}{m.group(2) or ''})",
        texte,
    )


def main() -> int:
    verifier = "--check" in sys.argv
    perimes = []
    for readme in sorted(LABS.glob("[0-9][0-9]-*/README.md")):
        if PRIVES.match(readme.parent.name):
            miroir = DOCS / page(readme.parent.name)
            if miroir.exists():
                perimes.append(miroir.name)
                if not verifier:
                    miroir.unlink()
            continue
        cible = DOCS / page(readme.parent.name)
        attendu = convertir(readme.read_text(encoding="utf-8"))
        actuel = cible.read_text(encoding="utf-8") if cible.exists() else None
        if actuel != attendu:
            perimes.append(cible.name)
            if not verifier:
                cible.write_text(attendu, encoding="utf-8", newline="\n")
        for image in sorted((readme.parent / "img").glob("*")):
            copie = DOCS / "img" / image.name
            if not copie.exists() or copie.read_bytes() != image.read_bytes():
                perimes.append(f"img/{image.name}")
                if not verifier:
                    copie.parent.mkdir(exist_ok=True)
                    shutil.copyfile(image, copie)
    action = "à mettre à jour" if verifier else "mis à jour"
    print(f"{len(perimes)} fichier(s) {action}" + (" : " + ", ".join(perimes) if perimes else ""))
    return 1 if verifier and perimes else 0


if __name__ == "__main__":
    sys.exit(main())
