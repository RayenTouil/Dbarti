import 'adaptation.dart';
import 'enumerations.dart';
import 'nutriments.dart';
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
    this.part = 1,
    this.cuisine = false,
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

  /// Taille de l'assiette : 1 = la portion de la recette, 1,25 = un quart de plus (sportif), 0,75 = plus léger.
  double part;

  /// Déjà cuisiné : ses ingrédients sont sortis du frigo et ne sont plus à acheter.
  bool cuisine;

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
  int get kcal => ((_recette.kcalParPortion + (_accompagnement?.kcalParPortion ?? 0)) * part).round();

  /// « grande assiette (×1,5) » quand ce n'est pas la portion de la recette.
  String? get assiette => part == 1
      ? null
      : '${part > 1 ? 'grande' : 'petite'} assiette (×${part.toString().replaceFirst('.0', '').replaceFirst('.', ',')})';

  /// Protéines, glucides, lipides et fibres par personne.
  Nutriments get nutriments => (_recette.nutriments + (_accompagnement?.nutriments ?? Nutriments.zero)) * part;

  /// « Dorade grillée + Riz pilaf ».
  String get titre => [for (final r in recettes) r.titre].join(' + ');

  List<Adaptation> get adaptations => List.unmodifiable(_adaptations);

  /// Change le plat du repas. Les adaptations et l'accompagnement de l'ancien plat disparaissent.
  void changerRecette(Recette recette) {
    _recette = recette;
    _accompagnement = null;
    part = 1;
    cuisine = false;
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
        part: (j['part'] as num?)?.toDouble() ?? 1,
        cuisine: j['cuisine'] as bool? ?? false,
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
        if (part != 1) 'part': part,
        if (cuisine) 'cuisine': true,
        'recette': _recette.id,
        if (_accompagnement != null) 'accompagnement': _accompagnement!.id,
        'adaptations': [for (final a in _adaptations) a.versJson()],
      };
}
