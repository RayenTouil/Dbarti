// Écran 12 — La semaine se remplit : 21 carreaux. Un plat refusé est marqué « remplacé ».
// Si la préparation échoue : assiette vide, « Réessayer », et l'ancienne semaine est gardée.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/ecran_glacure.dart';
import '../composants/elements.dart';
import '../composants/mouvement.dart';
import '../modeles/planning_semaine.dart';
import '../services/service_authentification.dart';
import '../services/service_planning.dart';
import '../theme/couleurs.dart';
import '../theme/typographie.dart';
import 'coquille_onglets.dart';

class EcranGeneration extends StatefulWidget {
  const EcranGeneration({super.key});

  @override
  State<EcranGeneration> createState() => _EcranGenerationState();
}

class _EcranGenerationState extends State<EcranGeneration> {
  PlanningSemaine? _semaine;
  String? _erreur;
  int _poses = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _generer());
  }

  Future<void> _generer() async {
    setState(() => _erreur = null);
    final service = context.read<ServicePlanning>();
    try {
      final p = await service.genererSemaine(context.read<ServiceAuthentification>().utilisateurCourant!);
      if (!mounted) return;
      setState(() => _semaine = p);
      await _poser(p.repas.length);
    } catch (_) {
      if (mounted) setState(() => _erreur = service.erreur ?? 'La préparation a échoué.');
    }
  }

  /// Les carreaux arrivent un par un.
  Future<void> _poser(int total) async {
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _poses = total);
      return;
    }
    while (mounted && _poses < total) {
      setState(() => _poses++);
      await Future<void>.delayed(const Duration(milliseconds: 110));
    }
  }

  void _voir() => allerAuxOnglets(Navigator.of(context));

  @override
  Widget build(BuildContext context) => Scaffold(body: _erreur == null ? _mur() : _panne());

  Widget _mur() {
    final p = _semaine;
    final fini = p != null && _poses >= p.repas.length;
    final refus = context.read<ServicePlanning>().remplacements;
    return EcranGlacure(
      teinte: Teinte.cobalt,
      titre: fini ? '21 repas vérifiés' : 'On remplit la semaine',
      pied: [if (fini) Bouton(key: const Key('voir-semaine'), libelle: 'Voir ma semaine', onPressed: _voir)],
      children: [
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.7,
          children: [
            for (var i = 0; i < (p?.repas.length ?? 0); i++)
              i < _poses ? Pose(child: _carreau(p!, i, refus.containsKey(p.repas[i]))) : const SizedBox(),
          ],
        ),
        if (!fini) Center(child: Text('Chaque plat est vérifié.', style: Textes.doux)),
        if (fini) Info(child: Text(_resume(refus))),
        if (fini && context.read<ServicePlanning>().sansIA)
          const Info(
            key: Key('sans-ia'),
            ton: TonInfo.attention,
            child: Text('Composée sans IA : le service ne répond pas. Les plats sont quand même vérifiés.'),
          ),
      ],
    );
  }

  static String _resume(Map<Object, String> refus) {
    if (refus.isEmpty) return 'Tous les plats conviennent.';
    final pluriel = refus.length > 1 ? 's' : '';
    return '${refus.length} plat$pluriel remplacé$pluriel. ${refus.values.toSet().join('. ')}.';
  }

  Widget _carreau(PlanningSemaine p, int i, bool remplace) => Stack(
        fit: StackFit.expand,
        children: [
          Carreau(recette: p.repas[i].recette, teinte: Teinte.tour(i), hauteur: 66),
          if (remplace)
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: Couleurs.vert,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text('remplacé', style: Textes.texte(11, fort: true, couleur: Colors.white)),
              ),
            ),
        ],
      );

  Widget _panne() {
    final ancienne = context.read<ServicePlanning>().planning != null;
    return EcranGlacure(
      key: const Key('erreur-generation'),
      teinte: Teinte.piment,
      titre: 'L’assiette est vide',
      pied: [
        Bouton(libelle: 'Réessayer', icone: LucideIcons.refreshCw, onPressed: _generer),
        if (ancienne)
          Lien(libelle: 'Voir l’ancienne semaine', onPressed: _voir)
        else
          Lien(libelle: 'Revoir mon profil', onPressed: () => Navigator.of(context).maybePop()),
      ],
      children: [
        const Center(child: Assiette(teinte: Teinte.blanc, taille: 200)),
        Text(_erreur!, style: Textes.texte(16.5)),
        if (ancienne) Text('Votre ancienne semaine est gardée.', style: Textes.doux),
      ],
    );
  }
}
