import 'package:dbarti/donnees/base_de_donnees.dart';
import 'package:dbarti/donnees/depot_donnees.dart';
import 'package:dbarti/donnees/source_donnees.dart';
import 'package:flutter_test/flutter_test.dart';

/// Une base en ligne simulée : des documents avec leur date de modification.
class _EnLigne {
  final Map<String, List<Map<String, dynamic>>> collections = {};
  final List<(String, DateTime?)> demandes = [];
  bool coupe = false;

  Future<List<Map<String, dynamic>>> lire(String c, DateTime? depuis) async {
    demandes.add((c, depuis));
    if (coupe) throw StateError('pas d’Internet');
    return [
      for (final d in collections[c] ?? const <Map<String, dynamic>>[])
        if (depuis == null || DateTime.parse(d['majLe'] as String).isAfter(depuis)) d,
    ];
  }
}

final _ojjaThon = {
  'id': 'w-ojja-thon',
  'titre': 'Ojja au thon',
  'photoUrl': 'https://upload.wikimedia.org/ojja.jpg',
  'tempsPreparationMin': 20,
  'portions': 2,
  'kcalParPortion': 450,
  'regimesCompatibles': [],
  'cuisine': 'Orientale',
  'typesRepas': ['dejeuner', 'diner'],
  'lignes': [
    {'ingredient': 'oeuf', 'quantite': 4, 'unite': 'pièce'},
    {'ingredient': 'thon', 'quantite': 160, 'unite': 'g'},
    {'ingredient': 'harissa', 'quantite': 20, 'unite': 'g'},
  ],
  'etapes': [
    {'ordre': 1, 'instruction': 'Faites revenir la harissa.'},
  ],
  'equipements': ['plaque', 'poele'],
  'source': {'nom': 'Wikibooks', 'url': 'https://en.wikibooks.org/wiki/Cookbook:Ojja', 'licence': 'CC BY-SA 4.0'},
  'statut': 'verifiee',
  'majLe': '2026-12-04T03:00:00.000',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<DepotDonnees> charger(_EnLigne enLigne, BaseDeDonnees copie) => DepotDonnees.charger(
        source: SourceSynchronisee(fichiers: SourceFichiers(), copie: copie, enLigne: enLigne.lire),
      );

  test('une recette et un ingrédient ajoutés en ligne arrivent dans l’application', () async {
    final enLigne = _EnLigne()
      ..collections['ingredients'] = [
        {'id': 'harissa', 'nom': 'Harissa', 'rayon': 'Épicerie', 'kcalPour100g': 70, 'majLe': '2026-12-04T02:00:00.000'},
      ]
      ..collections['recettes'] = [_ojjaThon];
    final d = await charger(enLigne, BaseDeDonneesMemoire());
    expect(d.recettes, hasLength(23));
    final r = d.recette('w-ojja-thon');
    expect(r.origine['source']['licence'], 'CC BY-SA 4.0');
    expect(d.connaissancesAgent['typesDeRepas']['w-ojja-thon'], ['dejeuner', 'diner']);
  });

  test('seules les nouveautés sont relues, et sans Internet la copie locale suffit', () async {
    final copie = BaseDeDonneesMemoire();
    final enLigne = _EnLigne()
      ..collections['ingredients'] = [
        {'id': 'harissa', 'nom': 'Harissa', 'rayon': 'Épicerie', 'kcalPour100g': 70, 'majLe': '2026-12-04T02:00:00.000'},
      ]
      ..collections['recettes'] = [_ojjaThon];
    await charger(enLigne, copie);
    enLigne.demandes.clear();

    await charger(enLigne, copie);
    expect(enLigne.demandes.firstWhere((x) => x.$1 == 'recettes').$2, DateTime.parse('2026-12-04T03:00:00.000'));

    enLigne.coupe = true;
    final horsLigne = await charger(enLigne, copie);
    expect(horsLigne.recette('w-ojja-thon').titre, 'Ojja au thon');
  });

  test('une recette avec un ingrédient inconnu est ignorée sans bloquer le reste', () async {
    final enLigne = _EnLigne()..collections['recettes'] = [_ojjaThon];
    final d = await charger(enLigne, BaseDeDonneesMemoire());
    expect(d.recettes, hasLength(22));
  });

  test('les prix collectés remplacent ceux de démonstration ; un produit sans ingrédient est ignoré', () async {
    final enLigne = _EnLigne()
      ..collections['catalogues/carrefour/produits'] = [
        {
          'id': '6191',
          'reference': '6191',
          'libelle': 'Tomates rondes 1 kg',
          'conditionnement': '1 kg',
          'prixDT': 1.65,
          'rayon': 'Fruits et légumes',
          'ingredient': 'tomate',
          'photoUrl': 'https://back.carrefour.tn/media/tomate.webp',
          'disponible': true,
          'majLe': '2026-12-04T04:00:00.000',
        },
        {
          'id': '1234',
          'reference': '1234',
          'libelle': 'Brosse WC',
          'conditionnement': '1 pièce',
          'prixDT': 9.8,
          'rayon': 'Entretien',
          'ingredient': null,
          'disponible': true,
          'majLe': '2026-12-04T04:00:00.000',
        },
      ];
    final d = await charger(enLigne, BaseDeDonneesMemoire());
    final c = d.enseigne('carrefour').catalogue;
    final tomate = c.rechercherProduit(d.ingredient('tomate'))!;
    expect(tomate.prixDT, 1.65);
    expect(tomate.photoUrl, contains('tomate.webp'));
    expect(c.produits.map((p) => p.libelle), ['Tomates rondes 1 kg']); // ni produit de démonstration, ni brosse
    expect(c.dateMiseAJour, DateTime.parse('2026-12-04T04:00:00.000'));
  });
}
