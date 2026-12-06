import 'dart:convert';

import '../modeles/enumerations.dart';
import '../modeles/profil_nutritionnel.dart';
import '../modeles/recette.dart';
import '../modeles/repas.dart';
import '../outils/horloge.dart';
import 'agent_ia_local.dart';

/// Demande à l'IA une réponse JSON qui suit [schema] ; renvoie le texte, ou null.
typedef DemandeIA = Future<String?> Function(String consigne, Map<String, Object?> schema);

/// Agent IA gratuit : Gemini par Firebase AI Logic (offre gratuite, formule Spark, aucune clé
/// dans l'application). Le code garde d'abord les recettes possibles (allergies, exclusions,
/// régime) ; Gemini choisit parmi elles ; ServicePlanning revérifie chaque plat.
/// Gemini ne reçoit ni le nom, ni l'e-mail, ni les allergies.
///
/// Si Gemini ne répond pas (limite gratuite atteinte, pas d'Internet), l'agent local compose
/// la semaine, et l'application le dit (« sans IA »).
class AgentIAGemini extends AgentIALocal {
  AgentIAGemini(super.depot, this._demander);

  final DemandeIA _demander;

  static const schema = <String, Object?>{
    'type': 'object',
    'properties': {
      'jours': {
        'type': 'array',
        'description': '7 jours, du lundi au dimanche',
        'items': {
          'type': 'object',
          'properties': {
            'petitDejeuner': {'type': 'string'},
            'dejeuner': {'type': 'string'},
            'diner': {'type': 'string'},
          },
          'required': ['petitDejeuner', 'dejeuner', 'diner'],
        },
      },
    },
    'required': ['jours'],
  };

  /// Les recettes que ce profil peut manger (le reste n'est jamais montré à l'IA).
  List<Recette> candidates(ProfilNutritionnel p) => [
        for (final r in depot.recettes)
          if (!r.contientAllergene(p.allergies) &&
              !r.contientIngredient(p.exclus) &&
              r.convientAuRegime(p.regime) &&
              !(r.aVerifier && p.allergies.isNotEmpty) &&
              typesServis(r).isNotEmpty)
            r,
      ];

  String consigne(ProfilNutritionnel p, List<Recette> recettes, int variante) {
    final lignes = [
      for (final r in recettes)
        '${r.id} | ${r.titre} | ${typesServis(r).map((t) => t.name).join(',')} | ${r.kcalParPortion} kcal | ${r.tempsPreparationMin} min | ${r.cuisine}',
    ];
    return '''
Compose les repas d'une semaine (7 jours, du lundi au dimanche) pour une famille.
- Cible : environ ${p.besoinKcal} kcal par jour et par personne, objectif « ${p.objectif.libelle} ».
- Cuisines aimées : ${p.cuisinesPreferees.isEmpty ? 'toutes' : p.cuisinesPreferees.join(', ')}. Temps conseillé : ${p.tempsMaxMinutes} min par repas.
- Budget : ${p.budgetHebdoDT?.round() ?? '?'} DT par semaine pour ${p.nbPersonnes} personne(s).
- Pas deux fois le même plat le même jour, pas plus de deux fois par semaine.
- Version ${variante + 1} : une semaine différente des précédentes.
Utilise seulement ces identifiants, et seulement pour le repas indiqué (3e colonne) :
${lignes.join('\n')}''';
  }

  @override
  Future<List<Repas>> composerMenus(ProfilNutritionnel p, {int variante = 0}) async {
    final secoursLocal = await super.composerMenus(p, variante: variante);
    final recettes = candidates(p);
    try {
      final texte = await _demander(consigne(p, recettes, variante), schema).timeout(const Duration(seconds: 40));
      final jours = (jsonDecode(texte!) as Map<String, dynamic>)['jours'] as List;
      final permises = {for (final r in recettes) r.id: r};
      final repas = [
        for (final r in secoursLocal) _choix(r, jours, permises) ?? r,
      ];
      final choisis = repas.where((r) => !secoursLocal.contains(r)).length;
      secours = choisis < 15; // l'IA a donné moins de 15 plats utilisables
      return repas;
    } catch (_) {
      secours = true;
      return secoursLocal;
    }
  }

  /// Le plat choisi par l'IA pour ce repas, s'il est permis, servi à ce repas, et pas déjà pris ce jour-là.
  Repas? _choix(Repas prevu, List<dynamic> jours, Map<String, Recette> permises) {
    final j = jourSeul(prevu.jour).difference(lundiDe(prevu.jour)).inDays;
    if (j >= jours.length) return null;
    final duJour = jours[j] as Map<String, dynamic>;
    final r = permises[duJour[prevu.type.name]];
    if (r == null || !servieAuRepas(r, prevu.type)) return null;
    final autres = [for (final t in TypeRepas.values) if (t != prevu.type) duJour[t.name]];
    if (autres.contains(r.id)) return null;
    return Repas(jour: prevu.jour, type: prevu.type, portions: prevu.portions, recette: r);
  }
}
