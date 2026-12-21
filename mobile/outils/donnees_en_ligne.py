"""Télécharge les données publiques de Firestore (recettes, ingrédients, enseignes, prix) dans un fichier JSON.

Sert à dessiner les captures avec les vraies recettes. Lecture seule, sans compte ni clé :
    python outils/donnees_en_ligne.py build/donnees_en_ligne.json
"""
import json
import pathlib
import sys
import urllib.parse
import urllib.request

BASE = "https://firestore.googleapis.com/v1/projects/dbari-8eb19/databases/(default)/documents/"


def valeur(v):
    genre, x = next(iter(v.items()))
    if genre == "integerValue":
        return int(x)
    if genre == "mapValue":
        return {k: valeur(y) for k, y in x.get("fields", {}).items()}
    if genre == "arrayValue":
        return [valeur(y) for y in x.get("values", [])]
    return None if genre == "nullValue" else x


def collection(chemin):
    docs, page = {}, None
    while True:
        q = {"pageSize": 300, **({"pageToken": page} if page else {})}
        with urllib.request.urlopen(BASE + chemin + "?" + urllib.parse.urlencode(q), timeout=40) as r:
            j = json.load(r)
        for d in j.get("documents", []):
            doc = {k: valeur(v) for k, v in d.get("fields", {}).items()}
            doc.setdefault("id", d["name"].split("/")[-1])
            docs[doc["id"]] = doc
        page = j.get("nextPageToken")
        if not page:
            return docs


if __name__ == "__main__":
    sortie = pathlib.Path(sys.argv[1])
    sortie.parent.mkdir(parents=True, exist_ok=True)
    donnees = {c: collection(c) for c in ("ingredients", "recettes", "enseignes")}
    produits = collection("catalogues/carrefour/produits")
    donnees["produits"] = {"carrefour": {k: p for k, p in produits.items() if p.get("ingredient") and p.get("disponible") is not False}}
    sortie.write_text(json.dumps(donnees, ensure_ascii=False), encoding="utf-8")
    print({c: len(d) for c, d in donnees.items()}, "produits lus :", len(produits), "reliés :", len(donnees["produits"]["carrefour"]))
