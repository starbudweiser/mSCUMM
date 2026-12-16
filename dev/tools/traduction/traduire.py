#!/usr/bin/env python3
"""Traduit l'export ScummTR d'un jeu en mscumm_fr.tsv, avec un modèle local (mlx-lm).

Usage : calcul-lourd "<venv>/bin/python" traduire.py <modèle> <export.txt> <mscumm_fr.tsv>
"""
import re
import sys
import textwrap

from mlx_lm import generate, load

LARGEUR, LIGNES = 38, 2  # zone de dialogue des jeux SCUMM V1/V2

CONSIGNE = (
    "Tu traduis en français le jeu d'aventure humoristique Maniac Mansion (LucasArts, 1987). "
    "Garde les noms propres (Dave, Sandy, Dr Fred, Edna, Ed, Ted). Ton naturel, familier, drôle, "
    "répliques courtes. Les jeunes se tutoient. Si le texte est un nom d'objet, réponds par le "
    "nom avec son article (ex. : « front door » devient « la porte d'entrée »). "
    "Vocabulaire : stamp = timbre ; uncanceled = non oblitéré ; grating = la grille ; "
    "doorbell = la sonnette ; package = le colis ; developer = révélateur ; "
    "tentacle = le Tentacule (masculin) ; Weird Ed = Ed le Dingue. "
    "Réponds uniquement par la traduction, sans guillemets ni commentaire."
)

# Verbes de Maniac Mansion : colonnes étroites, longueurs comptées.
VERBES = {
    "Push": "Pousse", "Pull": "Tire", "Give": "Donne", "Open": "Ouvrir", "Close": "Fermer",
    "Read": "Lire", "Walk to": "Aller à", "Pick up": "Prendre", "What is": "Voir",
    "Unlock": "Déverr.", "New kid": "Perso", "Use": "Utilise", "Turn on": "Allumer",
    "Turn off": "Eteindre", "Fix": "Réparer",
}


def est_un_nom(source):
    return len(source.split()) <= 4 and not re.search(r"[.!?^:]\s*$", source)


def ajuster(source, fr):
    """Verbes imposés ; noms d'objets sans point ni majuscule à l'article."""
    source = source.replace("@", "").rstrip()
    if source in VERBES:
        return VERBES[source]
    if est_un_nom(source):
        fr = fr.rstrip(".")
        fr = re.sub(r"^(La|Le|Les|Un|Une|Des) |^L'", lambda m: m.group(0).lower(), fr)
    return fr


def traduire(modele, tok, texte):
    messages = [{"role": "user", "content": f"{CONSIGNE}\n\nTexte : {texte}"}]
    prompt = tok.apply_chat_template(messages, add_generation_prompt=True)
    sortie = generate(modele, tok, prompt=prompt, max_tokens=120, verbose=False)
    sortie = sortie.strip().split("\n")[0].strip(" \"«»")
    return sortie.replace("’", "'").replace("…", "^").replace("\t", " ")


def mettre_en_page(pages):
    """Recoupe chaque page en lignes ; le surplus passe à la page suivante."""
    resultat = []
    for page in pages:
        lignes = textwrap.wrap(page, LARGEUR) or [""]
        for i in range(0, len(lignes), LIGNES):
            resultat.append("\\001".join(lignes[i : i + LIGNES]))
    return "\\003".join(resultat)


def main():
    modele, tok = load(sys.argv[1])
    lignes = open(sys.argv[2], encoding="cp1252").read().splitlines()
    sources = list(dict.fromkeys(l for l in lignes if l and not l.startswith(";;")))
    with open(sys.argv[3], "w", encoding="utf-8") as out:
        for n, source in enumerate(sources, 1):
            # Codes (variables, noms) et textes sans lettres : laissés tels quels.
            codes = set(re.findall(r"\\(\d{3})", source))
            if codes - {"001", "003"} or not re.search(r"[A-Za-z]{2}", source):
                continue
            pages = [p.replace("\\001", " ").replace("^", "...").strip() for p in source.split("\\003")]
            fr = mettre_en_page([traduire(modele, tok, p) if p else "" for p in pages])
            out.write(f"{source.replace('@', '').rstrip()}\t{ajuster(source, fr)}\n")
            out.flush()
            if n % 100 == 0:
                print(f"{n}/{len(sources)}", flush=True)
    print("fini")


if __name__ == "__main__":
    main()
