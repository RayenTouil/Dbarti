import '../modeles/recette.dart';

const _accents = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'î': 'i', 'ï': 'i',
  'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'œ': 'oe', '’': "'",
};

/// « Méditerranéenne » → « mediterraneenne » : la recherche ignore accents et majuscules.
String sansAccents(String s) => s.toLowerCase().split('').map((c) => _accents[c] ?? c).join();

/// Recettes dont le titre, la cuisine ou un ingrédient contient [texte], dans la [cuisine] choisie.
List<Recette> chercherRecettes(List<Recette> recettes, {String texte = '', String? cuisine}) {
  final cherche = sansAccents(texte.trim());
  bool contient(String s) => sansAccents(s).contains(cherche);
  return [
    for (final r in recettes)
      if ((cuisine == null || r.cuisine == cuisine) &&
          (cherche.isEmpty ||
              contient(r.titre) ||
              contient(r.cuisine) ||
              r.lignes.any((l) => contient(l.ingredient.nom))))
        r,
  ];
}
