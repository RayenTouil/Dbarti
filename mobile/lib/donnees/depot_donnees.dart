import 'package:flutter/services.dart' show AssetBundle;

import '../modeles/catalogue.dart';
import '../modeles/enseigne.dart';
import '../modeles/enumerations.dart';
import '../modeles/equipement.dart';
import '../modeles/ingredient.dart';
import '../modeles/produit.dart';
import '../modeles/profil_nutritionnel.dart';
import '../modeles/recette.dart';
import '../modeles/referentiel.dart';
import 'source_donnees.dart';

/// Charge les données de démonstration de `assets/donnees/*.json`
/// (recettes, ingrédients, enseignes, catalogues) et les met à disposition par identifiant.
class DepotDonnees implements Referentiel {
  DepotDonnees._();

  final Map<String, Ingredient> _ingredients = {};
  final Map<String, Recette> _recettes = {};
  final Map<String, Enseigne> _enseignes = {};
  final Map<TypeEquipement, Equipement> _equipements = {
    for (final t in TypeEquipement.values) t: Equipement(type: t),
  };
  Map<String, dynamic> _connaissancesAgent = {};

  /// Base de connaissances de l'agent IA local (agent_ia.json).
  Map<String, dynamic> get connaissancesAgent => _connaissancesAgent;

  /// Charge les données communes depuis [source] (par défaut : les fichiers de l'application).
  /// Une recette ou un produit illisible (ingrédient inconnu) est ignoré, sans bloquer le reste.
  static Future<DepotDonnees> charger({AssetBundle? bundle, SourceDonnees? source}) async {
    final donnees = await (source ?? SourceFichiers(bundle: bundle)).charger();
    final d = DepotDonnees._().._connaissancesAgent = _savoir(donnees);
    for (final j in donnees.ingredients.values) {
      final i = Ingredient.depuisJson(j);
      d._ingredients[i.id] = i;
    }
    for (final j in donnees.recettes.values) {
      if (j['statut'] == 'retiree') continue;
      try {
        final r = Recette.depuisJson(j, d);
        d._recettes[r.id] = r;
      } on Object {
        continue;
      }
    }
    for (final e in donnees.enseignes.values) {
      final id = e['id'] as String;
      d._enseignes[id] = Enseigne(
        id: id,
        nom: e['nom'] as String,
        siteWeb: e['siteWeb'] as String,
        livraisonDisponible: e['livraisonDisponible'] as bool? ?? false,
        description: e['description'] as String? ?? '',
        catalogue: _catalogue(donnees.catalogues[id], d),
      );
    }
    return d;
  }

  static Catalogue _catalogue(Map<String, dynamic>? j, Referentiel r) {
    final produits = <Produit>[];
    for (final p in (j?['produits'] as List? ?? const [])) {
      try {
        produits.add(Produit.depuisJson(p as Map<String, dynamic>, r));
      } on Object {
        continue; // ingrédient inconnu ou conditionnement illisible
      }
    }
    return Catalogue(dateMiseAJour: DateTime.tryParse(j?['dateMiseAJour'] as String? ?? '') ?? DateTime(2026), produits: produits);
  }

  /// Connaissances de l'agent local : le fichier agent_ia.json, complété par les champs
  /// des recettes ajoutées en ligne (types de repas, méthodes sans appareil, ingrédient local).
  static Map<String, dynamic> _savoir(DonneesCommunes donnees) {
    final savoir = {...donnees.connaissancesAgent};
    for (final cle in ['typesDeRepas', 'methodes', 'ingredientsLocaux']) {
      savoir[cle] = {...?savoir[cle] as Map<String, dynamic>?};
    }
    for (final r in donnees.recettes.values) {
      final id = r['id'] as String;
      if (r['typesRepas'] case final List<dynamic> t) (savoir['typesDeRepas'] as Map<String, dynamic>)[id] = t;
      if (r['methodes'] case final Map<String, dynamic> m) (savoir['methodes'] as Map<String, dynamic>)[id] = m;
      if (r['ingredientLocal'] case final String l) (savoir['ingredientsLocaux'] as Map<String, dynamic>)[id] = l;
    }
    return savoir;
  }

  @override
  Ingredient ingredient(String id) =>
      _ingredients[id] ?? (throw ArgumentError('Ingrédient inconnu : $id'));

  @override
  Recette recette(String id) => _recettes[id] ?? (throw ArgumentError('Recette inconnue : $id'));

  @override
  Enseigne enseigne(String id) => _enseignes[id] ?? (throw ArgumentError('Enseigne inconnue : $id'));

  @override
  Equipement equipement(TypeEquipement type) => _equipements[type]!;

  @override
  List<Recette> get recettes => List.unmodifiable(_recettes.values);

  @override
  List<TypeRepas> typesDe(Recette r) => [
        for (final t in (_connaissancesAgent['typesDeRepas'] as Map<String, dynamic>)[r.id] as List? ?? const [])
          enumDepuisNom(TypeRepas.values, t as String),
      ];

  @override
  List<Enseigne> get enseignes => List.unmodifiable(_enseignes.values);

  @override
  List<Ingredient> get ingredients => List.unmodifiable(_ingredients.values);

  /// Ingrédients proposés dans « Aliments que je ne mange pas » (écran 06), par ordre alphabétique.
  List<Ingredient> get ingredientsTries =>
      [..._ingredients.values]..sort((a, b) => a.nom.toLowerCase().compareTo(b.nom.toLowerCase()));

  /// Pays qui ont assez de recettes pour faire la base d'une semaine, du plus fourni au moins fourni.
  late final List<String> pays = () {
    final n = <String, int>{};
    for (final r in _recettes.values) {
      if (r.pays.isNotEmpty) n[r.pays] = (n[r.pays] ?? 0) + 1;
    }
    return [for (final p in n.keys) if (n[p]! >= 8 || p == ProfilNutritionnel.paysParDefaut) p]
      ..sort((a, b) => n[b]!.compareTo(n[a]!));
  }();

  /// Cuisines proposées, dans l'ordre de l'écran 07.
  static const cuisines = [
    'Tunisienne', 'Italienne', 'Indienne', 'Mexicaine', 'Méditerranéenne', 'Asiatique', 'Orientale', 'Américaine', 'Française',
  ];
}
