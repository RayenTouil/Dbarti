import 'dart:convert';

import '../modeles/enumerations.dart';
import '../outils/format.dart';
import '../modeles/profil_nutritionnel.dart';
import '../modeles/recette.dart';
import '../modeles/repas.dart';
import '../services/nutritionniste.dart';
import 'agent_ia_local.dart';

/// Demande à l'IA une réponse JSON qui suit [schema] ; renvoie le texte, ou null.
typedef DemandeIA = Future<String?> Function(String consigne, Map<String, Object?> schema);

/// Agent IA gratuit : Gemini par Firebase AI Logic (offre gratuite, formule Spark, aucune clé
/// dans l'application). Gemini joue le nutritionniste : il reçoit les besoins et une sélection de
/// recettes sûres, et propose la semaine. Le code part de sa proposition et ne change que ce qui
/// s'éloigne des besoins (calories, protéines, répétitions, budget) ; ServicePlanning revérifie tout.
/// Gemini ne reçoit ni le nom, ni l'e-mail, ni les allergies.
class AgentIAGemini extends AgentIALocal {
  AgentIAGemini(super.depot, this._demander);

  final DemandeIA _demander;

  static const _repas = {
    'type': 'object',
    'properties': {
      'plat': {'type': 'string', 'description': 'identifiant du plat'},
      'avec': {'type': 'string', 'description': 'identifiant de ce qui le complète, ou vide si le plat suffit'},
    },
    'required': ['plat'],
  };
  static const schema = <String, Object?>{
    'type': 'object',
    'properties': {
      'jours': {
        'type': 'array',
        'description': '7 jours, du lundi au dimanche',
        'items': {
          'type': 'object',
          'properties': {'petitDejeuner': _repas, 'dejeuner': _repas, 'diner': _repas},
          'required': ['petitDejeuner', 'dejeuner', 'diner'],
        },
      },
    },
    'required': ['jours'],
  };

  String consigne(ProfilNutritionnel p, Nutritionniste n, int variante) {
    String ligne(Fiche f) {
      final r = f.recette;
      return '${r.id} | ${r.titre} | ${r.pays.isEmpty ? r.cuisine : r.pays} | ${r.kcalParPortion} kcal | '
          '${r.nutriments.proteines.round()} g prot. | ${r.nutriments.fibres.round()} g fibres | ${r.tempsPreparationMin} min';
    }

    String liste(Iterable<Fiche> l) => l.map(ligne).join('\n');
    // Le frigo : d'abord ce qui doit être cuisiné cette semaine, avec son dernier jour.
    final presses = [
      for (final r in n.reserve.where((r) => r.jourLimite != null && r.jourLimite! <= 6).toList()
        ..sort((a, b) => a.jourLimite!.compareTo(b.jourLimite!)))
        '${r.ingredient.nom} (${formaterQuantite(r.grammes, 'g')}, au plus tard ${joursLongs[r.jourLimite!.clamp(0, 6)]})',
    ].take(15);
    final autres = {for (final r in n.reserve) if (r.jourLimite == null || r.jourLimite! > 6) r.ingredient.nom}.take(15);
    return '''
Tu es nutritionniste et tu aimes la bonne cuisine. Compose la semaine d'une personne (7 jours, du lundi au dimanche).
Elle doit atteindre son objectif, ne jamais avoir faim, et avoir envie de chaque repas.
- Objectif : « ${p.objectif.libelle} ». Par jour : environ ${p.besoinKcal} kcal, ${p.proteinesG} g de protéines, ${p.glucidesG} g de glucides, ${p.lipidesG} g de lipides, au moins ${Nutritionniste.fibresParJour.round()} g de fibres.
- Au moins ${p.partPays} % des repas viennent de ce pays : ${p.pays}. Les autres font voyager.
- Cuisines aimées : ${p.cuisinesPreferees.isEmpty ? 'toutes' : p.cuisinesPreferees.join(', ')}. En semaine, ${p.tempsMaxMinutes} min par repas ; plus le week-end.
- Budget : ${p.budgetHebdoDT?.round() ?? '?'} DT par semaine pour ${p.nbPersonnes} personne(s).
- Pas de schéma répété : un plat complet reste seul ; ajoute une salade, une soupe ou un féculent (« avec ») seulement quand le repas en a besoin.
- Change de viande, de féculent et de style d'un repas à l'autre. Du poisson et des légumes secs au moins deux fois. Aucun plat principal deux fois.
${presses.isEmpty ? '' : '- Dans le frigo, à cuisiner avant la date (sinon c\'est jeté) : ${presses.join(' ; ')}. Place des plats qui les utilisent avant ces jours.\n'}${autres.isEmpty ? '' : '- Aussi à la maison : ${autres.join(', ')}.\n'}- Version ${variante + 1} : une semaine différente des précédentes.
Utilise seulement ces identifiants, chacun dans sa liste.
PETITS-DÉJEUNERS
${liste(n.selection(n.plats[TypeRepas.petitDejeuner]!, 35))}
PLATS (déjeuner ou dîner)
${liste(n.selection({...n.plats[TypeRepas.dejeuner]!, ...n.plats[TypeRepas.diner]!}, 110))}
POUR COMPLÉTER (« avec »)
${liste(n.selection(n.complements, 35))}''';
  }

  @override
  Future<List<Repas>> composerMenus(ProfilNutritionnel p,
      {int variante = 0, List<Set<Recette>> historique = const [], List<Reserve> reserve = const [], int premierJour = 0}) async {
    final n = nutritionniste(p, variante, historique, reserve: reserve, premierJour: premierJour);
    List<Menu?>? souhaites;
    try {
      final texte = await _demander(consigne(p, n, variante), schema).timeout(const Duration(seconds: 40));
      souhaites = _lire(texte!, n);
    } catch (_) {
      souhaites = null; // limite gratuite atteinte, pas d'Internet, réponse illisible
    }
    secours = souhaites == null || souhaites.nonNulls.length < 12;
    return enRepas(p, composer(n, souhaites: souhaites));
  }

  /// Les 21 repas proposés ; null à la place d'un plat inventé, interdit ou servi au mauvais repas.
  List<Menu?> _lire(String texte, Nutritionniste n) {
    final jours = (jsonDecode(texte) as Map<String, dynamic>)['jours'] as List;
    final complements = {for (final f in n.complements) f.recette.id: f.recette};
    final plats = {
      for (final t in TypeRepas.values) t: {for (final f in n.plats[t]!) f.recette.id: f.recette},
    };
    return [
      for (var i = 0; i < 21; i++)
        switch (i ~/ 3 < jours.length ? (jours[i ~/ 3] as Map)[Nutritionniste.typeDe(i).name] : null) {
          {'plat': final String id} && final Map m when plats[Nutritionniste.typeDe(i)]!.containsKey(id) =>
            Menu(plats[Nutritionniste.typeDe(i)]![id]!, complement: complements[m['avec']]),
          _ => null,
        },
    ];
  }
}
