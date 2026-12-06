import '../modeles/enumerations.dart';
import '../modeles/recette.dart';

/// Part des besoins du jour servie à chaque repas.
const partDuRepas = {
  TypeRepas.petitDejeuner: .25,
  TypeRepas.dejeuner: .40,
  TypeRepas.diner: .35,
};

/// Un plat qui apporte au moins 80 % des calories visées pour le repas se mange seul.
const seuilPlatSeul = .8;

/// Ingrédients qui rendent un plat rassasiant (riz, pâtes, pain, semoule, pommes de terre…).
final _feculent = RegExp(
    r'riz|penne|pate|spaghetti|nouille|semoule|couscous|pain|tortilla|pomme-de-terre|patate|boulgour|frik|quinoa|orge|farine|lentille|pois-chiche|mais|tagliatelle|vermicelle|mlawi|galette');

bool aUnFeculent(Recette r) => r.lignes.any((l) => _feculent.hasMatch(l.ingredient.id));

/// L'accompagnement à servir avec [plat], ou null si le plat suffit.
///
/// Pas de règle fixe : un plat copieux reste seul ; un plat léger (poisson grillé…) reçoit
/// ce qui rapproche le plus le repas de sa cible (sans le rendre plus loin de la cible qu'avant) : un féculent s'il n'en a pas, sinon des
/// légumes ou une salade. [candidates] doivent déjà être sûres pour le profil ; [dejaPris]
/// (accompagnements déjà servis cette semaine) sert à varier.
Recette? choisirAccompagnement(
  Recette plat,
  TypeRepas type,
  int besoinKcalJour,
  Iterable<Recette> candidates, {
  Set<Recette> dejaPris = const {},
}) {
  if (type == TypeRepas.petitDejeuner) return null;
  final cible = besoinKcalJour * partDuRepas[type]!;
  if (plat.kcalParPortion >= cible * seuilPlatSeul) return null;
  final manque = cible - plat.kcalParPortion;
  final voulu = aUnFeculent(plat) ? RoleRecette.entree : RoleRecette.accompagnement;
  double ecart(Recette r) =>
      (r.kcalParPortion - manque).abs() + (r.role == voulu ? 0 : 250) + (dejaPris.contains(r) ? 150 : 0);
  final options = [
    for (final r in candidates)
      // Il doit rapprocher le repas de sa cible : jamais un repas deux fois trop lourd.
      if (r != plat &&
          (r.role == RoleRecette.accompagnement || r.role == RoleRecette.entree) &&
          r.kcalParPortion < 2 * manque)
        r,
  ]..sort((a, b) {
      final e = ecart(a).compareTo(ecart(b));
      return e != 0 ? e : a.id.compareTo(b.id);
    });
  return options.firstOrNull;
}
