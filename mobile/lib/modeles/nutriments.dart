/// Protéines, glucides, lipides et fibres, en grammes.
class Nutriments {
  const Nutriments({this.proteines = 0, this.glucides = 0, this.lipides = 0, this.fibres = 0});

  final double proteines;
  final double glucides;
  final double lipides;
  final double fibres;

  static const zero = Nutriments();

  /// Ingrédient sans valeurs connues : la répartition moyenne d'un repas mixte (15 / 55 / 30 %).
  factory Nutriments.moyens(double kcal) =>
      Nutriments(proteines: kcal * .15 / 4, glucides: kcal * .55 / 4, lipides: kcal * .30 / 9);

  Nutriments operator +(Nutriments n) => Nutriments(
        proteines: proteines + n.proteines,
        glucides: glucides + n.glucides,
        lipides: lipides + n.lipides,
        fibres: fibres + n.fibres,
      );

  Nutriments operator *(double f) =>
      Nutriments(proteines: proteines * f, glucides: glucides * f, lipides: lipides * f, fibres: fibres * f);

  static Nutriments? depuisJson(Object? j) => j is! Map
      ? null
      : Nutriments(
          proteines: (j['proteines'] as num).toDouble(),
          glucides: (j['glucides'] as num).toDouble(),
          lipides: (j['lipides'] as num).toDouble(),
          fibres: (j['fibres'] as num).toDouble(),
        );
}
