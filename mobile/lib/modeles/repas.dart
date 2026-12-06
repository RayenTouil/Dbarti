import 'adaptation.dart';
import 'enumerations.dart';
import 'recette.dart';
import 'referentiel.dart';

/// Repas — un des 21 repas du planning.
/// Association « utilise » → Recette [1] (le plat) et → Recette [0..1] (l'accompagnement) ;
/// composition « porte » 1 ◆— 0..* Adaptation.
class Repas {
  Repas({
    required DateTime jour,
    required TypeRepas type,
    required int portions,
    required Recette recette,
    Recette? accompagnement,
    List<Adaptation> adaptations = const [],
  })  : _jour = jour,
        _type = type,
        _portions = portions,
        _recette = recette,
        _accompagnement = accompagnement,
        _adaptations = List.of(adaptations);

  final DateTime _jour;
  final TypeRepas _type;
  final int _portions;
  Recette _recette;
  Recette? _accompagnement;
  final List<Adaptation> _adaptations;

  DateTime get jour => _jour;
  TypeRepas get type => _type;
  int get portions => _portions;

  /// Le plat du repas.
  Recette get recette => _recette;

  /// Ce qui est servi avec le plat quand il ne suffit pas (riz, salade…), sinon null.
  Recette? get accompagnement => _accompagnement;

  /// Le plat, puis l'accompagnement s'il y en a un.
  List<Recette> get recettes => [_recette, ?_accompagnement];

  /// Calories par personne : le plat et son accompagnement.
  int get kcal => _recette.kcalParPortion + (_accompagnement?.kcalParPortion ?? 0);

  /// « Dorade grillée + Riz pilaf ».
  String get titre => [for (final r in recettes) r.titre].join(' + ');

  List<Adaptation> get adaptations => List.unmodifiable(_adaptations);

  /// Change le plat du repas. Les adaptations et l'accompagnement de l'ancien plat disparaissent.
  void changerRecette(Recette recette) {
    _recette = recette;
    _accompagnement = null;
    _adaptations.clear();
  }

  void changerAccompagnement(Recette? accompagnement) => _accompagnement = accompagnement;

  /// Ajoute les adaptations proposées par l'agent IA (composition : le repas les possède).
  void ajouterAdaptations(List<Adaptation> adaptations) => _adaptations.addAll(adaptations);

  bool get estAdapte => _adaptations.isNotEmpty;

  factory Repas.depuisJson(Map<String, dynamic> j, Referentiel r) => Repas(
        jour: DateTime.parse(j['jour'] as String),
        type: enumDepuisNom(TypeRepas.values, j['type'] as String),
        portions: j['portions'] as int,
        recette: r.recette(j['recette'] as String),
        accompagnement: switch (j['accompagnement']) {
          final String id => r.recette(id),
          _ => null,
        },
        adaptations: [
          for (final a in (j['adaptations'] as List? ?? const []))
            Adaptation.depuisJson(a as Map<String, dynamic>),
        ],
      );

  Map<String, dynamic> versJson() => {
        'jour': _jour.toIso8601String(),
        'type': _type.name,
        'portions': _portions,
        'kcal': kcal,
        'recette': _recette.id,
        if (_accompagnement != null) 'accompagnement': _accompagnement!.id,
        'adaptations': [for (final a in _adaptations) a.versJson()],
      };
}
