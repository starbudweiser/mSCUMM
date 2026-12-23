#!/usr/bin/env python3
"""Traduit l'export ScummTR d'un jeu en mscumm_fr.tsv, avec un modèle local (mlx-lm).

Usage : calcul-lourd "<venv>/bin/python" traduire.py <modèle> <export.txt> <mscumm_fr.tsv> <jeu>
<jeu> : identifiant ScummTR (maniacv1, atlantis…).
"""
import re
import sys
import textwrap

from mlx_lm import generate, load

LARGEUR, LIGNES = 38, 2  # zone de dialogue des jeux SCUMM V1/V2 ; les suivants coupent seuls

JEUX = {
    "maniacv1": "Maniac Mansion (LucasArts, 1987), comédie d'horreur avec des adolescents",
    "maniacv2": "Maniac Mansion (LucasArts, 1987), comédie d'horreur avec des adolescents",
    "zakv1": "Zak McKracken (LucasArts, 1988), comédie de science-fiction",
    "zakv2": "Zak McKracken (LucasArts, 1988), comédie de science-fiction",
    "atlantis": "Indiana Jones and the Fate of Atlantis (LucasArts, 1992), aventure archéologique",
    "monkey2": "Monkey Island 2 (LucasArts, 1991), comédie de pirates",
    "gk1": "Gabriel Knight : Sins of the Fathers (Sierra, 1993), enquête surnaturelle à La Nouvelle-Orléans",
    "gk2": "Gabriel Knight 2 : The Beast Within (Sierra, 1995), enquête sur des loups-garous en Bavière",
    "pq4": "Police Quest IV : Open Season (Sierra, 1993), polar à Los Angeles",
    "lsl7": "Leisure Suit Larry 7 : Love for Sail! (Sierra, 1996), comédie coquine en croisière",
}

CONSIGNE = (
    "Tu traduis en français le jeu d'aventure {jeu}. "
    "Garde les noms propres. Ton naturel, vivant, "
    "répliques courtes. Si le texte est un nom d'objet, réponds par le "
    "nom avec son article (ex. : « front door » devient « la porte d'entrée »). "
    "Réponds uniquement par la traduction, sans guillemets ni commentaire."
)

VOCABULAIRE = {
    "maniacv1": "stamp = timbre ; uncanceled = non oblitéré ; grating = la grille ; doorbell = la sonnette ; "
    "package = le colis ; developer = révélateur ; tentacle = le Tentacule (masculin) ; Weird Ed = Ed le Dingue ; "
    "les jeunes se tutoient",
    "gk1": "Schattenjäger reste tel quel ; Grace est l'assistante de Gabriel et ils se vouvoient ; narrateur au vouvoiement neutre",
    "pq4": "le héros John Carey est inspecteur à la brigade criminelle du LAPD ; officer = l'agent ; "
    "homicide = la criminelle ; squad room = la salle de la brigade ; evidence = les indices ; slug = balle ; "
    "badge = l'insigne ; les policiers entre collègues se tutoient ; narrateur au vouvoiement neutre",
    "lsl7": "Larry Laffer, dragueur malchanceux, sur le paquebot P.M.S. Bouncy ; narrateur moqueur qui "
    "vouvoie Larry ; jeux de mots adaptés plutôt que traduits mot à mot",
    "atlantis": "orichalcum = orichalque ; whip = le fouet ; dig site = le site de fouilles ; Indy tutoie Sophia",
}

# Verbes imposés : colonnes étroites, longueurs comptées.
VERBES = {
    "Push": "Pousse", "Pull": "Tire", "Give": "Donne", "Open": "Ouvrir", "Close": "Fermer",
    "Read": "Lire", "Walk to": "Aller à", "Pick up": "Prendre", "What is": "Voir",
    "Unlock": "Déverr.", "New kid": "Perso", "Use": "Utilise", "Turn on": "Allumer",
    "Turn off": "Eteindre", "Fix": "Réparer",
    "Look at": "Examiner", "Talk to": "Parler",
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


def traduire(modele, tok, texte, jeu):
    consigne = CONSIGNE.format(jeu=JEUX.get(jeu, jeu))
    if jeu in VOCABULAIRE:
        consigne += f" Vocabulaire : {VOCABULAIRE[jeu]}."
    messages = [{"role": "user", "content": f"{consigne}\n\nTexte : {texte}"}]
    prompt = tok.apply_chat_template(messages, add_generation_prompt=True)
    sortie = generate(modele, tok, prompt=prompt, max_tokens=400, verbose=False)
    sortie = sortie.strip().split("\n")[0].strip(" \"«»")
    return sortie.replace("’", "'").replace("…", "^").replace("\t", " ")


def normaliser(ligne):
    """Clé d'un texte, identique à celle que calcule le moteur. None : non traduisible."""
    # Codes de tête (voix, animation) : le moteur les garde de son côté.
    ligne = re.sub(r"^(\\255\\(010|009)\\\d{3}\\\d{3})+", "", ligne)
    ligne = ligne.replace("\\255\\001", "\\001").replace("\\255\\003", "\\003")
    if "\\255" in ligne:  # variables, sons en cours de phrase
        return None
    codes = [int(c) for c in re.findall(r"\\(\d{3})", ligne)]
    if any(c >= 32 for c in codes) or not ligne.isascii():
        return None
    ligne = re.sub(r"\\(?!001|003)\d{3}", " ", ligne.replace("@", ""))
    ligne = re.sub(r" +", " ", ligne).strip()
    return ligne if re.search(r"[A-Za-z]{2}", ligne) else None


def sources_sci(chemin):
    """Extrait produit par mscumm_dump (jeux Sierra SCI32) : une clé par ligne, \\n et \\r échappés."""
    lignes = open(chemin, encoding="cp850").read().splitlines()
    return list(dict.fromkeys(l for l in lignes if re.search(r"[A-Za-z]{2}", l) and "|" not in l))


def mettre_en_page(pages, coupe):
    """V1/V2 : recoupe chaque page en lignes, le surplus passe à la page suivante."""
    if not coupe:
        return "\\003".join(pages)
    resultat = []
    for page in pages:
        lignes = textwrap.wrap(page, LARGEUR) or [""]
        for i in range(0, len(lignes), LIGNES):
            resultat.append("\\001".join(lignes[i : i + LIGNES]))
    return "\\003".join(resultat)


def main():
    jeu = sys.argv[4]
    coupe = jeu.endswith(("v1", "v2"))
    if jeu in ("gk1", "gk2", "pq4", "lsl7"):
        modele, tok = load(sys.argv[1])
        sources = sources_sci(sys.argv[2])
        with open(sys.argv[3], "w", encoding="utf-8") as out:
            for n, source in enumerate(sources, 1):
                texte = re.sub(r"(\\[nr])+", " ", source).strip()
                out.write(f"{source}\t{traduire(modele, tok, texte, jeu)}\n")
                out.flush()
                if n % 100 == 0:
                    print(f"{n}/{len(sources)}", flush=True)
        print("fini")
        return
    modele, tok = load(sys.argv[1])
    lignes = open(sys.argv[2], encoding="cp1252").read().splitlines()
    cles = (normaliser(l) for l in lignes if not l.startswith(";;"))
    sources = list(dict.fromkeys(c for c in cles if c))
    with open(sys.argv[3], "w", encoding="utf-8") as out:
        for n, source in enumerate(sources, 1):
            pages = [p.replace("\\001", " ").replace("^", "...").strip() for p in source.split("\\003")]
            if source in VERBES:
                fr = VERBES[source]
            else:
                fr = ajuster(source, mettre_en_page([traduire(modele, tok, p, jeu) if p else "" for p in pages], coupe))
            out.write(f"{source}\t{fr}\n")
            out.flush()
            if n % 100 == 0:
                print(f"{n}/{len(sources)}", flush=True)
    print("fini")


if __name__ == "__main__":
    main()
