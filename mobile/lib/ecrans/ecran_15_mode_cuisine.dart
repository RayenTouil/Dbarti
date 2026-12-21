// Écran 15 — Mode cuisine : une consigne par écran, en grand, lisible à un mètre.
// Le minuteur d'une étape continue quand on change d'étape.
import 'dart:async';

import 'package:flutter/material.dart' hide Adaptation;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/ecran_glacure.dart';
import '../composants/elements.dart';
import '../donnees/depot_donnees.dart';
import '../modeles/adaptation.dart';
import '../modeles/enumerations.dart';
import '../modeles/ligne_ingredient.dart';
import '../modeles/recette.dart';
import '../modeles/repas.dart';
import '../outils/format.dart';
import '../services/service_frigo.dart';
import '../services/service_planning.dart';
import '../theme/couleurs.dart';
import '../theme/typographie.dart';

class EcranModeCuisine extends StatefulWidget {
  const EcranModeCuisine({super.key, required this.recette, this.adaptations = const [], this.lignes, this.repas});
  final Recette recette;
  final List<Adaptation> adaptations;

  /// Les quantités cuisinées (portions de la fiche) ; par défaut celles de la recette.
  final List<LigneIngredient>? lignes;

  /// Le repas de la semaine, marqué « cuisiné » à la fin.
  final Repas? repas;

  @override
  State<EcranModeCuisine> createState() => _EcranModeCuisineState();
}

class _EcranModeCuisineState extends State<EcranModeCuisine> {
  int _index = 0;
  Timer? _tic;

  /// Étape dont le minuteur tourne, et secondes qui restent.
  int? _etapeMinuteur;
  int _restant = 0;

  @override
  void dispose() {
    _tic?.cancel();
    super.dispose();
  }

  void _basculerMinuteur() {
    if (_etapeMinuteur == _index) return _arreter();
    _tic?.cancel();
    setState(() {
      _etapeMinuteur = _index;
      _restant = widget.recette.etapes[_index].dureeMinuteur! * 60;
    });
    _tic = Timer.periodic(const Duration(seconds: 1), (_) => _avancer());
  }

  void _arreter() {
    _tic?.cancel();
    setState(() => _etapeMinuteur = null);
  }

  void _avancer() {
    if (!mounted) return;
    if (_restant > 1) return setState(() => _restant--);
    final etape = _etapeMinuteur! + 1;
    _arreter();
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('C’est l’heure ! (étape $etape)')));
  }

  void _aller(int delta) {
    final suivant = _index + delta;
    if (suivant >= widget.recette.etapes.length) {
      _terminer();
      return;
    }
    if (suivant < 0) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _index = suivant);
  }

  /// « C'est prêt » : ce que le plat a utilisé sort du frigo, et le repas est cuisiné.
  Future<void> _terminer() async {
    final messager = ScaffoldMessenger.of(context);
    final navigateur = Navigator.of(context);
    final frigo = context.read<ServiceFrigo>();
    final planning = context.read<ServicePlanning>();
    final pris = await frigo.cuisiner(widget.lignes ?? widget.recette.lignes);
    if (widget.repas case final r?) await planning.marquerCuisine(r);
    navigateur.pop();
    messager.showSnackBar(SnackBar(
      content: Text(pris == 0 ? 'Bon appétit !' : 'Bon appétit ! $pris ingrédient${pris > 1 ? 's' : ''} sorti${pris > 1 ? 's' : ''} du frigo.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final etapes = widget.recette.etapes;
    final etape = etapes[_index];
    final adaptation = widget.adaptations
        .where((a) => a.type == TypeAdaptation.equipement && a.ordreEtape == etape.ordre)
        .firstOrNull;
    final derniere = _index == etapes.length - 1;
    return Scaffold(
      body: EcranGlacure(
        teinte: Teinte.vert,
        titre: 'Étape ${_index + 1} sur ${etapes.length}',
        tailleTitre: 24,
        retour: true,
        sousEntete: Pas(etape: _index + 1, total: etapes.length, sur: Teinte.vert),
        pied: [
          Row(
            spacing: 10,
            children: [
              Expanded(child: Bouton(libelle: 'Avant', teinte: Teinte.blanc, onPressed: () => _aller(-1))),
              Expanded(
                flex: 2,
                child: Bouton(
                  key: const Key('etape-suivante'),
                  libelle: derniere ? 'C’est prêt' : 'Suivant',
                  teinte: derniere ? Teinte.vert : Teinte.miel,
                  onPressed: () => _aller(1),
                ),
              ),
            ],
          ),
        ],
        children: [
          Text(adaptation?.instruction ?? etape.instruction, key: const Key('consigne'), style: Textes.titre(29, hauteur: 1.16)),
          if (adaptation != null)
            Info(
              child: Text('Adapté à votre cuisine : ${titreAdaptation(adaptation).toLowerCase()}. ${adaptation.conseil ?? ''}'.trim()),
            ),
          if (_etapeMinuteur != null && _etapeMinuteur != _index)
            Info(
              ton: TonInfo.attention,
              child: Text('Minuteur de l’étape ${_etapeMinuteur! + 1} : ${formaterMinuteur(_restant)}',
                  key: const Key('minuteur-autre-etape')),
            ),
          const SizedBox(height: 4),
          Center(child: etape.dureeMinuteur == null ? _plat() : _minuteur(etape.dureeMinuteur!)),
        ],
      ),
    );
  }

  Widget _plat() =>
      Plat(recette: context.read<DepotDonnees>().recette(widget.recette.id), teinte: Teinte.miel, taille: 210);

  /// L'assiette est le bouton du minuteur.
  Widget _minuteur(int minutes) {
    final tourne = _etapeMinuteur == _index;
    return Semantics(
      button: true,
      child: GestureDetector(
        key: const Key('bouton-minuteur'),
        onTap: _basculerMinuteur,
        child: Assiette(
          teinte: Teinte.miel,
          taille: 220,
          child: SizedBox(
            width: 140,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(formaterMinuteur(tourne ? _restant : minutes * 60),
                      key: const Key('minuteur'), style: Textes.titre(50)),
                  Text(tourne ? 'Arrêter' : 'Lancer', style: Textes.texte(17, fort: true)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
