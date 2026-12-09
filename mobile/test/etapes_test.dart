// Les étapes des recettes de l'application sont détaillées : on peut cuisiner sans deviner.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _simple(String t) => t
    .toLowerCase()
    .replaceAll('œ', 'oe')
    .replaceAll(RegExp('[àâä]'), 'a')
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[îï]'), 'i')
    .replaceAll(RegExp('[ôö]'), 'o')
    .replaceAll(RegExp('[ùûü]'), 'u')
    .replaceAll('ç', 'c')
    .replaceAll('’', "'");

/// Le mot qui doit apparaître dans les étapes : « huile-olive » → « olive », « oeuf » → « oeuf ».
String _motCle(String id) => id.split('-').last.replaceAll(RegExp(r's$'), '');

void main() {
  final recettes = (jsonDecode(File('assets/donnees/recettes.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();

  for (final r in recettes) {
    group(r['titre'] as String, () {
      final etapes = (r['etapes'] as List).cast<Map<String, dynamic>>();
      final textes = [for (final e in etapes) e['instruction'] as String];

      test('au moins 4 étapes, numérotées dans l’ordre', () {
        expect(etapes.length, greaterThanOrEqualTo(4));
        expect([for (final e in etapes) e['ordre']], [for (var i = 1; i <= etapes.length; i++) i]);
      });

      test('commence par la préparation des ingrédients', () {
        expect(textes.first, startsWith('Préparation'));
      });

      test('chaque ingrédient est nommé dans les étapes', () {
        final tout = _simple(textes.join(' '));
        for (final l in (r['lignes'] as List).cast<Map<String, dynamic>>()) {
          expect(tout, contains(_motCle(l['ingredient'] as String)), reason: '${l['ingredient']} absent');
        }
      });

      test('chaque étape est une vraie consigne (au moins 70 caractères)', () {
        for (final t in textes) {
          expect(t.length, greaterThanOrEqualTo(70), reason: t);
        }
      });

      test('chaque cuisson dit son feu et sa durée, avec un minuteur', () {
        for (final e in etapes) {
          final t = _simple(e['instruction'] as String);
          if (!RegExp(r'\b(cuire|cuisez|mijoter|dorer|revenir|sauter|griller|frire)\b').hasMatch(t)) continue;
          if (t.contains('hors du feu')) continue;
          expect(RegExp(r'feu (doux|moyen|vif)|four|frissonn|ebullition|bouillante').hasMatch(t), isTrue, reason: 'feu ? ${e['instruction']}');
          expect(e['dureeMinuteur'], isNotNull, reason: 'minuteur ? ${e['instruction']}');
        }
      });
    });
  }
}
