"""Dessine les diagrammes UML de Dbarti (SVG, puis PNG avec Chrome).

    python fabriquer.py                 tous les diagrammes
    CHROME="C:/.../chrome.exe" python fabriquer.py

Les noms sont ceux du code (mobile/lib). Un seul fichier à modifier quand le code change.
"""
import os
import pathlib
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from html import escape

ICI = pathlib.Path(__file__).resolve().parent
POLICES = ICI.parents[2] / "mobile" / "assets" / "polices"
CHROME = os.environ.get("CHROME", r"C:\Program Files\Google\Chrome\Application\chrome.exe")
L, H = 1780, 800

MIEL, VERT, COBALT, PIMENT = ("#FFEBC6", "#A8640A"), ("#DDF0E3", "#0C4A31"), ("#DCE6FA", "#14316F"), ("#FBE0DC", "#7E190B")
BRUN, DOUX, TRAIT = "#2B1B13", "#62534A", "#6B5D54"


class Dessin:
    def __init__(self):
        self.x = []
        self.fonds = []  # sous les traits, sur les lignes de vie

    def ligne(self, *pts, pointille=False, fleche=None, couleur=TRAIT, ep=2.5):
        d = "M" + " L".join(f"{x} {y}" for x, y in pts)
        self.x.append(f'<path d="{d}" fill="none" stroke="{couleur}" stroke-width="{ep}"'
                      + (' stroke-dasharray="9 7"' if pointille else "") + (f' marker-end="url(#{fleche})"' if fleche else "") + "/>")

    def texte(self, x, y, t, taille=22, gras=False, ancre="start", couleur=BRUN, titre=False, fond=None):
        if fond:
            larg = len(t) * taille * .49 + 8
            x0 = x - (larg / 2 if ancre == "middle" else larg - 6 if ancre == "end" else 6)
            self.fonds.append(f'<rect x="{x0:.0f}" y="{y - taille * .95:.0f}" width="{larg:.0f}" height="{taille * 1.16:.0f}" rx="5" fill="{fond}"/>')
        style = "font-family:Bagel" if titre else f"font-family:Rubik;font-weight:{600 if gras else 400}"
        self.x.append(f'<text x="{x}" y="{y}" font-size="{taille}" text-anchor="{ancre}" fill="{couleur}" style="{style}">{escape(t)}</text>')

    def boite(self, x, y, l, h, fond, bord, r=14, ep=2.5):
        self.x.append(f'<rect x="{x}" y="{y}" width="{l}" height="{h}" rx="{r}" fill="{fond}" stroke="{bord}" stroke-width="{ep}"/>')

    def svg(self):
        def fl(i, d, plein, c=TRAIT):
            return (f'<marker id="{i}" viewBox="-1 -1 14 14" refX="11" refY="6" markerWidth="15" markerHeight="15" orient="auto" markerUnits="userSpaceOnUse">'
                    f'<path d="{d}" fill="{plein}" stroke="{c}" stroke-width="1.8" stroke-linejoin="round"/></marker>')
        defs = fl("pleine", "M0 0 L12 6 L0 12 Z", TRAIT) + fl("ouverte", "M0 0 L12 6 L0 12", "none")
        defs += ('<marker id="herite" viewBox="-1 -1 22 22" refX="19" refY="10" markerWidth="24" markerHeight="24" orient="auto" markerUnits="userSpaceOnUse">'
                 f'<path d="M0 0 L20 10 L0 20 Z" fill="#fff" stroke="{TRAIT}" stroke-width="2"/></marker>')
        return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {L} {H}" width="{L}" height="{H}"><defs>{defs}</defs>{"".join(self.fonds + self.x)}</svg>'


# ------------------------------------------------------------------ Cas d'utilisation
def cas_utilisation():
    d = Dessin()
    d.boite(330, 12, 1080, 776, "#FFFFFF", "#0C4A31", 28, 3)
    d.texte(1385, 52, "Dbarti", 30, ancre="end", couleur="#0C4A31", titre=True)

    def cas(x, y, t, c, l=400):
        d.x.append(f'<ellipse cx="{x}" cy="{y}" rx="{l / 2}" ry="38" fill="{c[0]}" stroke="{c[1]}" stroke-width="2.5"/>')
        d.texte(x, y + 8, t, 24, ancre="middle")

    def acteur(x, y, nom, systeme=None):
        if systeme:
            d.boite(x - 140, y - 46, 280, 92, "#F1F6F0", TRAIT, 14)
            d.texte(x, y - 10, "«système externe»", 19, ancre="middle", couleur=DOUX)
            d.texte(x, y + 24, nom, 25, True, "middle")
            return
        d.x.append(f'<g stroke="{BRUN}" stroke-width="3.5" fill="none" stroke-linecap="round"><circle cx="{x}" cy="{y - 48}" r="17" fill="#fff"/>'
                   f'<path d="M{x} {y - 31} V{y + 14} M{x - 28} {y - 14} H{x + 28} M{x} {y + 14} L{x - 22} {y + 46} M{x} {y + 14} L{x + 22} {y + 46}"/></g>')
        d.texte(x, y + 78, nom, 26, True, "middle")

    ys = dict(lire=75, compte=175, profil=285, semaine=385, cuisine=490, courses=595, frigo=700)
    for k in ("lire", "compte"):
        d.ligne((170, 125), (362, ys[k]))
    for k in ("profil", "semaine", "cuisine", "courses", "frigo"):
        d.ligne((170, 490), (362, ys[k]))
    d.ligne((130, 420), (130, 218), fleche="herite")
    d.ligne((762, ys["compte"]), (1480, 175))
    d.ligne((762, ys["semaine"]), (1480, 385))
    d.ligne((1332, 700), (1480, 700))
    d.ligne((720, 356), (956, 305), pointille=True, fleche="ouverte")
    d.texte(826, 308, "«include»", 20, ancre="middle", couleur=DOUX)
    d.ligne((956, 471), (724, 412), pointille=True, fleche="ouverte")
    d.texte(880, 440, "«extend»", 20, ancre="middle", couleur=DOUX)
    d.ligne((930, 595), (764, 595), pointille=True, fleche="ouverte")
    d.texte(847, 583, "«extend»", 20, ancre="middle", couleur=DOUX)
    acteur(130, 130, "Visiteur")
    acteur(130, 490, "Utilisateur")
    acteur(1620, 175, "Firebase", True)
    acteur(1620, 385, "Gemini", True)
    acteur(1620, 700, "Tâche de nuit", True)
    cas(562, ys["lire"], "Consulter les recettes", MIEL)
    cas(562, ys["compte"], "Créer un compte, se connecter", MIEL)
    cas(562, ys["profil"], "Remplir le questionnaire", VERT)
    cas(562, ys["semaine"], "Générer la semaine", VERT)
    cas(562, ys["cuisine"], "Cuisiner pas à pas", VERT)
    cas(562, ys["courses"], "Faire ses courses", VERT)
    cas(562, ys["frigo"], "Gérer mon frigo", VERT)
    cas(1132, 285, "Vérifier allergies et appareils", COBALT)
    cas(1132, 490, "Remplacer un repas", COBALT)
    cas(1132, 595, "Ranger les achats au frigo", COBALT)
    cas(1132, 700, "Mettre à jour recettes et prix", PIMENT)
    return d.svg()


# ------------------------------------------------------------------ Classes
def classes():
    """Un arbre : aucun chemin ne revient à son point de départ. Associations simples, cardinalités 0, 1 et *."""
    d = Dessin()
    xs, ys, l = [10, 372, 734, 1096, 1458], [8, 276, 544], 312

    def classe(c, r, nom, attributs, methodes, couleur):
        x, y = xs[c], ys[r]
        h = 44 + 27 * len(attributs) + 27 * len(methodes) + (24 if methodes else 14)
        d.boite(x, y, l, h, "#FFFFFF", couleur[1], 12)
        d.x.append(f'<path d="M{x} {y + 44} V{y + 12} Q{x} {y} {x + 12} {y} H{x + l - 12} Q{x + l} {y} {x + l} {y + 12} V{y + 44} Z" fill="{couleur[0]}" stroke="{couleur[1]}" stroke-width="2.5"/>')
        d.texte(x + l / 2, y + 31, nom, 24, True, "middle")
        yy = y + 70
        for a in attributs:
            d.texte(x + 12, yy, "− " + a, 20.5)
            yy += 27
        if methodes:
            d.ligne((x, yy - 15), (x + l, yy - 15), couleur=couleur[1], ep=1.8)
            yy += 9
            for m in methodes:
                d.texte(x + 12, yy, "+ " + m, 20.5)
                yy += 27
        return h

    def lien(p, q, a, b, *entre):
        """Association simple entre deux bords ; a et b : cardinalités près de p et de q."""
        d.ligne(p, *entre, q)
        for (x, y), (vx, vy), t in ((p, entre[0] if entre else q, a), (q, entre[-1] if entre else p, b)):
            if vy == y:
                bas = t == "*" and "0..1" in (a, b)  # à l'étroit : l'étoile passe sous le trait
                d.texte(x + (7 if vx > x else -7), y + (26 if bas else -8), t, 21, True, "start" if vx > x else "end", couleur="#7E190B")
            else:
                d.texte(x + 9, y + (24 if vy > y else -9), t, 21, True, couleur="#7E190B")

    # ligne 0
    classe(0, 0, "Produit", ["libelle : String", "conditionnement : String", "prixDT : double", "ingredient : String"], ["coutPour(grammes)"], PIMENT)
    classe(1, 0, "Enseigne", ["nom : String", "siteWeb : String", "dateMiseAJour : Date"], ["rechercherProduit()"], PIMENT)
    classe(2, 0, "ProfilNutritionnel", ["objectif : Objectif", "allergies : Allergene [*]", "equipements : String [*]", "budgetHebdoDT : double"], ["calculerBesoin() : int"], VERT)
    classe(3, 0, "ListeCourses", ["dateCreation : Date", "totalDT : double"], ["generer(planning, frigo)", "calculerTotal() : double"], PIMENT)
    classe(4, 0, "ArticleCourse", ["ingredient : String", "quantite : double", "enStock : double", "prixDT : double"], ["aAcheter() : double"], PIMENT)
    # ligne 1
    classe(0, 1, "LigneIngredient", ["quantite : double", "unite : String"], [], MIEL)
    classe(1, 1, "Ingredient", ["nom : String", "kcalPour100g : double", "allergenes : Allergene [*]"], ["grammes(quantite, unite)"], MIEL)
    classe(2, 1, "Utilisateur", ["nomComplet : String", "email : String", "dateInscription : Date"], ["ajouterPlanning(p)"], VERT)
    classe(3, 1, "Frigo", ["cuisineDuMois : double", "jeteDuMois : double"], ["couverture(besoins)", "aFinirVite(jour)"], COBALT)
    classe(4, 1, "ArticleFrigo", ["ingredient : String", "quantite : double", "rangement : Rangement", "limite : Date"], ["joursRestants(jour) : int"], COBALT)
    # ligne 2
    classe(0, 2, "Recette", ["titre : String", "pays : String", "role : RoleRecette", "kcalParPortion : int"], ["contientAllergene(a)", "equipementsManquants(e)"], MIEL)
    classe(1, 2, "Repas", ["jour : Date", "type : TypeRepas", "portions : int", "cuisine : bool"], ["changerRecette(r)"], MIEL)
    classe(2, 2, "PlanningSemaine", ["dateDebut : Date", "cibleKcalJour : int"], ["kcalDuJour(jour) : int", "coutEstime() : double"], MIEL)
    # associations
    lien((xs[1], 90), (xs[0] + l, 90), "1", "*")                        # Enseigne - Produit
    lien((xs[2], 90), (xs[1] + l, 90), "*", "0..1")                     # Profil - Enseigne
    lien((xs[2] + 140, ys[1]), (xs[2] + 140, 212), "1", "0..1")         # Utilisateur - Profil
    lien((xs[2] + l, 330), (xs[3], 90), "1", "0..1", (xs[2] + l + 25, 330), (xs[2] + l + 25, 90))  # Utilisateur - ListeCourses
    lien((xs[3] + l, 90), (xs[4], 90), "1", "*")
    lien((xs[2] + l, 400), (xs[3], 400), "1", "1")                      # Utilisateur - Frigo
    lien((xs[3] + l, 400), (xs[4], 400), "1", "*")
    lien((xs[2] + 140, 453), (xs[2] + 140, ys[2]), "1", "*")            # Utilisateur - Planning
    lien((xs[2], 640), (xs[1] + l, 640), "1", "*")
    lien((xs[1], 640), (xs[0] + l, 640), "*", "1")
    lien((xs[0] + 140, ys[2]), (xs[0] + 140, 388), "1", "*")            # Recette - LigneIngredient
    lien((xs[0] + l, 350), (xs[1], 350), "*", "1")
    # énumérations
    d.boite(xs[3], 560, 674, 212, "#F1F6F0", TRAIT, 12, 2)
    d.texte(xs[3] + 18, 592, "«énumérations»", 21, couleur=DOUX)
    for i, (n, v) in enumerate([("Objectif", "équilibre, perte de poids, muscle, glycémie"), ("TypeRepas", "petit-déjeuner, déjeuner, dîner"),
                                ("RoleRecette", "plat, entrée, soupe, dessert…"), ("Rangement", "frigo, congélateur, placard"), ("Allergene", "gluten, lactose, œufs, arachides… (9)")]):
        d.texte(xs[3] + 18, 628 + 31 * i, n, 21, True)
        d.texte(xs[3] + 168, 628 + 31 * i, v, 21)
    return d.svg()


# ------------------------------------------------------------------ Séquences
def sequence(participants, etapes, cadre=None, pas=None):
    """etapes : (de, vers, texte[, 'retour']) ; de == vers : message à soi-même."""
    d = Dessin()
    n = len(participants)
    marge = 150
    xs = [marge + i * (L - 2 * marge - 60) / (n - 1) for i in range(n)]
    pas = pas or (H - 118) / (len(etapes) + .35)
    haut = [96 + pas * (i + .75) for i in range(len(etapes))]
    for x, (stereo, nom, c) in zip(xs, participants):
        d.fonds.append(f'<path d="M{x} 78 V{H - 8}" stroke="#B9ADA5" stroke-width="2" stroke-dasharray="9 7"/>')
        d.boite(x - 140, 4, 280, 76, c[0], c[1], 14)
        d.texte(x, 34, stereo, 18.5, ancre="middle", couleur=DOUX)
        d.texte(x, 63, nom, 21 if len(nom) > 20 else 24, True, "middle")
    if cadre:
        a, b, m, garde1, garde2 = cadre
        x0, x1 = xs[1] - 150, L - 8
        y0, y1, ym = haut[a] - pas * .64, haut[b] + pas * .36, haut[m] - pas * .74
        d.boite(x0, y0, x1 - x0, y1 - y0, "none", COBALT[1], 10, 2.5)
        d.boite(x0, y0, 62, 32, COBALT[0], COBALT[1], 6, 2)
        d.texte(x0 + 31, y0 + 24, "alt", 21, True, "middle")
        d.texte(x0 + 76, y0 + 24, garde1, 20, couleur=COBALT[1])
        d.ligne((x0, ym), (x1, ym), pointille=True, couleur=COBALT[1], ep=2)
        d.texte(x0 + 76, ym + 24, garde2, 20, couleur=COBALT[1])
    for i, e in enumerate(etapes):
        a, b, t = e[:3]
        y, retour = haut[i], len(e) > 3
        t = f"{i + 1} : {t}"
        if a == b:
            x = xs[a]
            d.boite(x - 7, y - pas * .34, 14, pas * .6, "#FFFFFF", TRAIT, 3, 2)
            d.ligne((x + 7, y - pas * .26), (x + 42, y - pas * .26), (x + 42, y + pas * .14), (x + 9, y + pas * .14), fleche="pleine")
            d.texte(x + 52, y + 2, t, 21.5, fond="#FFFFFF")
        else:
            s = 1 if xs[b] > xs[a] else -1
            d.ligne((xs[a], y), (xs[b] - 2 * s, y), pointille=retour, fleche="ouverte" if retour else "pleine")
            d.texte((xs[a] + xs[b]) / 2, y - 9, t, 21.5, ancre="middle", fond="#FFFFFF")
    return d.svg()


def seq_authentification():
    p = [("acteur", "Utilisateur", MIEL), ("écran", "Inscription", VERT), ("contrôleur", "ServiceAuthentification", VERT),
         ("système externe", "Firebase Auth", COBALT), ("base", "Firestore", PIMENT)]
    return sequence(p, [
        (0, 1, "nom, e-mail, mot de passe"),
        (1, 2, "inscrire(nom, email, mdp)"),
        (2, 2, "vérifier les formats"),
        (2, 3, "createUser(email, mdp)"),
        (3, 2, "uid et jeton d'accès", 1),
        (2, 4, "set utilisateurs/{uid}"),
        (4, 4, "même uid ?"),
        (4, 2, "document écrit", 1),
        (2, 1, "utilisateur", 1),
        (1, 0, "questionnaire, étape 1", 1),
    ])


def seq_semaine():
    p = [("acteur", "Utilisateur", MIEL), ("contrôleur", "ServicePlanning", VERT), ("externe", "AgentIA", VERT),
         ("système externe", "Gemini", COBALT), ("base", "Firestore", PIMENT)]
    return sequence(p, [
        (0, 1, "« Préparer ma semaine »"),
        (1, 2, "composerMenus(profil, frigo)"),
        (2, 2, "garder les recettes permises (allergies, régime, appareils)"),
        (2, 3, "recettes permises, besoins"),
        (3, 2, "21 repas proposés (JSON)", 1),
        (2, 2, "partir d'une semaine tirée au sort"),
        (2, 2, "noter, échanger, garder la meilleure semaine"),
        (2, 1, "21 repas", 1),
        (1, 1, "revérifier chaque recette"),
        (1, 1, "coutEstime() et budget"),
        (1, 4, "set utilisateurs/{uid}/donnees/plannings"),
        (1, 0, "21 repas vérifiés", 1),
    ], cadre=(3, 5, 5, "[Gemini répond]", "[pas de réponse]"))


def seq_frigo():
    p = [("acteur", "Utilisateur", MIEL), ("écran", "Courses, Cuisine", VERT), ("contrôleur", "ServiceCourses", VERT),
         ("contrôleur", "ServiceFrigo", COBALT), ("base", "Firestore", PIMENT)]
    return sequence(p, [
        (0, 1, "coche « Tomates »"),
        (1, 2, "marquerArticle(article)"),
        (2, 3, "rangerAchat(article)"),
        (3, 3, "date limite, frigo ou congélateur"),
        (3, 4, "set donnees/frigo"),
        (2, 2, "couvrir(frigo), calculerTotal()"),
        (2, 4, "set donnees/listes"),
        (1, 0, "article barré, nouveau total", 1),
        (0, 1, "« C'est prêt » après la recette"),
        (1, 3, "cuisiner(ingrédients)"),
        (3, 3, "prendre d'abord le lot le plus pressé"),
        (3, 4, "set donnees/frigo"),
    ])


def seq_nuit():
    p = [("planificateur", "GitHub Actions", MIEL), ("tâche", "serveur/ (Node.js)", VERT), ("site", "carrefour.tn", PIMENT),
         ("IA libre", "Groq", COBALT), ("base", "Firestore", PIMENT)]
    return sequence(p, [
        (0, 1, "2 h UTC : npm run prix"),
        (1, 2, "rayons d'aliments, page par page"),
        (2, 1, "produits, prix, stock", 1),
        (1, 1, "relier chaque produit à un ingrédient"),
        (1, 4, "écrire seulement les prix changés"),
        (0, 1, "npm run recettes:du-jour"),
        (1, 3, "page de recette à lire"),
        (3, 1, "recette structurée (JSON)", 1),
        (1, 1, "calories, régimes, allergènes : calculés par le code"),
        (1, 4, "5 recettes, avec la date majLe"),
    ])


TOUS = {
    "cas_utilisation": cas_utilisation, "classes": classes, "sequence_1_authentification": seq_authentification,
    "sequence_2_generer_la_semaine": seq_semaine, "sequence_3_courses_frigo_cuisine": seq_frigo, "sequence_4_collecte_de_nuit": seq_nuit,
}


def rendre(nom):
    svg = TOUS[nom]()
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        page = pathlib.Path(t) / "p.html"
        police = lambda f: (POLICES / f).as_uri()
        page.write_text(f"""<!doctype html><meta charset=utf-8><style>
@font-face{{font-family:Rubik;src:url({police('Rubik.ttf')});font-weight:300 900}}@font-face{{font-family:Bagel;src:url({police('BagelFatOne.ttf')})}}
body{{margin:0;background:#fff}}svg{{display:block}}</style>{svg}""", encoding="utf-8")
        subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files", f"--user-data-dir={t}/c",
                        "--force-device-scale-factor=2", f"--window-size={L},{H}", "--virtual-time-budget=3000", f"--screenshot={ICI / (nom + '.png')}", page.as_uri()],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60)
    return nom


if __name__ == "__main__":
    with ThreadPoolExecutor(3) as ex:
        for n in ex.map(rendre, sys.argv[1:] or list(TOUS)):
            print(n)
