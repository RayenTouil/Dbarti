import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'base_de_donnees.dart';

/// Les données communes à tous : ingrédients, recettes, enseignes, catalogues de prix.
class DonneesCommunes {
  DonneesCommunes({
    required this.ingredients,
    required this.recettes,
    required this.enseignes,
    required this.catalogues,
    required this.connaissancesAgent,
  });

  final Map<String, Map<String, dynamic>> ingredients;
  final Map<String, Map<String, dynamic>> recettes;
  final Map<String, Map<String, dynamic>> enseignes;

  /// Par enseigne : `{dateMiseAJour, produits: [...]}`.
  final Map<String, Map<String, dynamic>> catalogues;
  final Map<String, dynamic> connaissancesAgent;
}

/// D'où viennent les données communes.
abstract class SourceDonnees {
  Future<DonneesCommunes> charger();
}

/// Les fichiers de `assets/donnees` : toujours présents, même sans Internet.
class SourceFichiers implements SourceDonnees {
  SourceFichiers({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;
  final AssetBundle _bundle;

  Future<dynamic> _lire(String nom) async => jsonDecode(await _bundle.loadString('assets/donnees/$nom'));

  static Map<String, Map<String, dynamic>> parId(List<dynamic> l) =>
      {for (final x in l) (x as Map<String, dynamic>)['id'] as String: x};

  @override
  Future<DonneesCommunes> charger() async {
    final catalogues = await _lire('catalogues.json') as Map<String, dynamic>;
    return DonneesCommunes(
      ingredients: parId(await _lire('ingredients.json') as List),
      recettes: parId(await _lire('recettes.json') as List),
      enseignes: parId(await _lire('enseignes.json') as List),
      catalogues: {
        for (final MapEntry(:key, :value) in catalogues.entries)
          if (value is Map<String, dynamic>) key: value,
      },
      connaissancesAgent: await _lire('agent_ia.json') as Map<String, dynamic>,
    );
  }
}

/// Lit les nouveautés d'une collection en ligne depuis une date (null : tout).
typedef LecteurEnLigne = Future<List<Map<String, dynamic>>> Function(String collection, DateTime? depuis);

/// Fichiers + copie locale + nouveautés en ligne. Seuls les documents modifiés depuis la
/// dernière fois sont téléchargés : l'application ne relit pas toute la base à chaque lancement.
/// Sans Internet, on garde la copie locale.
class SourceSynchronisee implements SourceDonnees {
  SourceSynchronisee({required this.fichiers, required this.copie, required this.enLigne, this.delai = const Duration(seconds: 10)});

  final SourceDonnees fichiers;
  final BaseDeDonnees copie;
  final LecteurEnLigne enLigne;
  final Duration delai;

  /// Collections suivies : `catalogues/<enseigne>/produits` est lue par enseigne.
  static const collections = ['ingredients', 'recettes', 'enseignes'];
  static const boite = BaseDeDonnees.referentiel;

  @override
  Future<DonneesCommunes> charger() async {
    final base = await fichiers.charger();
    final tables = {'ingredients': base.ingredients, 'recettes': base.recettes, 'enseignes': base.enseignes};
    for (final c in collections) {
      tables[c]!.addAll(await _copieLocale(c));
      await _nouveautes(c, tables[c]!);
    }
    for (final e in base.enseignes.keys.toList()..addAll(tables['enseignes']!.keys)) {
      // Dès qu'une collecte réelle existe, les prix de démonstration ne sont plus utilisés.
      final c = 'catalogues/$e/produits';
      final produits = await _copieLocale(c);
      final dernier = await _nouveautes(c, produits);
      if (produits.isEmpty) continue;
      base.catalogues[e] = {
        'dateMiseAJour': dernier?.toIso8601String() ?? base.catalogues[e]?['dateMiseAJour'] ?? DateTime(2026).toIso8601String(),
        'produits': [for (final p in produits.values) if (p['disponible'] != false && p['ingredient'] != null) p],
      };
    }
    return base;
  }

  Future<Map<String, Map<String, dynamic>>> _copieLocale(String collection) async {
    final j = await copie.lire(boite, collection);
    return {for (final MapEntry(:key, :value) in (j?['documents'] as Map<String, dynamic>? ?? const {}).entries) key: value as Map<String, dynamic>};
  }

  /// Ajoute les documents modifiés en ligne ; renvoie la date de la dernière modification connue.
  Future<DateTime?> _nouveautes(String collection, Map<String, Map<String, dynamic>> table) async {
    final j = await copie.lire(boite, collection);
    var depuis = DateTime.tryParse(j?['depuis'] as String? ?? '');
    try {
      final docs = await enLigne(collection, depuis).timeout(delai);
      if (docs.isEmpty) return depuis;
      for (final d in docs) {
        table[d['id'] as String] = d;
        final maj = DateTime.tryParse(d['majLe'] as String? ?? '');
        if (maj != null && (depuis == null || maj.isAfter(depuis))) depuis = maj;
      }
      final locaux = await _copieLocale(collection)
        ..addEntries(docs.map((d) => MapEntry(d['id'] as String, d)));
      await copie.enregistrer(boite, collection, {'depuis': depuis?.toIso8601String(), 'documents': locaux});
    } catch (_) {
      // Pas d'Internet ou service indisponible : la copie locale suffit.
    }
    return depuis;
  }
}
