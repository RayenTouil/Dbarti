// Écran 13 — Remplacer un repas (séquence 4) : trois plats sûrs, avec l'effet sur le prix de la semaine.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../modeles/recette.dart';
import '../modeles/repas.dart';
import '../outils/format.dart';
import '../services/service_planning.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';

Future<void> afficherRemplacement(BuildContext context, Repas repas) async {
  final messager = ScaffoldMessenger.of(context);
  final remplace = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => FeuilleRemplacement(repas: repas),
  );
  if (remplace == true) {
    messager.showSnackBar(const SnackBar(content: Text('Plat remplacé. Courses recalculées.')));
  }
}

class FeuilleRemplacement extends StatefulWidget {
  const FeuilleRemplacement({super.key, required this.repas});
  final Repas repas;

  @override
  State<FeuilleRemplacement> createState() => _FeuilleRemplacementState();
}

class _FeuilleRemplacementState extends State<FeuilleRemplacement> {
  late final Future<List<(Recette, double)>> _propositions = _charger();
  bool _envoi = false;

  Future<List<(Recette, double)>> _charger() async {
    final service = context.read<ServicePlanning>();
    final recettes = await service.proposerRemplacements(widget.repas); // 2 à 6
    return [for (final r in recettes) (r, service.ecartDePrix(widget.repas, r))];
  }

  Future<void> _remplacer(Recette choix) async {
    if (_envoi) return;
    _envoi = true;
    final navigateur = Navigator.of(context);
    await context.read<ServicePlanning>().remplacer(widget.repas, choix); // 8-9 : remplacer(repas, recette)
    navigateur.pop(true);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Espaces.marge, 0, Espaces.marge, 12),
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Text('Changer d’assiette', style: Textes.titre(28)),
              Text('À droite : l’effet sur le prix de la semaine, en DT.', style: Textes.doux),
              FutureBuilder(future: _propositions, builder: (_, s) => _liste(s)),
              Center(child: Lien(libelle: 'Garder ce plat', onPressed: () => Navigator.of(context).pop(false))),
            ],
          ),
        ),
      );

  Widget _liste(AsyncSnapshot<List<(Recette, double)>> s) {
    if (s.hasError) return Info(ton: TonInfo.erreur, child: Text('Pas de proposition pour le moment : ${s.error}'));
    final props = s.data;
    if (props == null) return const Center(child: CircularProgressIndicator());
    if (props.isEmpty) {
      return const Info(ton: TonInfo.attention, child: Text('Aucun autre plat ne convient à votre profil.'));
    }
    return Column(
      spacing: 10,
      children: [
        for (final (i, (recette, ecart)) in props.indexed)
          Option(
            key: Key('proposition-$i'),
            titre: recette.titre,
            detail: '${recette.tempsPreparationMin} min · ${recette.kcalParPortion} kcal',
            selectionnee: false,
            debut: Plat(recette: recette, teinte: Teinte.tour(i), taille: 78),
            fin: Text(
              ecart == 0 ? '0,000' : formaterDT(ecart, unite: false, signe: true),
              style: Textes.texte(15, fort: true, couleur: ecart <= 0 ? Couleurs.vertFonce : Couleurs.erreur),
            ),
            onTap: () => _remplacer(recette),
          ),
      ],
    );
  }
}
