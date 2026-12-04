// Écran 05 — Questionnaire 2/6 : Objectif. Un seul choix, illustré par un plat.
// Objectif glycémie : avertissement « parlez-en à votre médecin ».
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../donnees/depot_donnees.dart';
import '../modeles/enumerations.dart';
import '../modeles/profil_nutritionnel.dart';
import '../theme/couleurs.dart';
import 'ecran_questionnaire.dart';

class EtapeObjectif extends StatefulWidget {
  const EtapeObjectif({super.key, required this.profil});
  final ProfilNutritionnel profil;

  @override
  State<EtapeObjectif> createState() => _EtapeObjectifState();
}

class _EtapeObjectifState extends EtatEtape<EtapeObjectif> {
  late Objectif _objectif = widget.profil.objectif;

  static const _plats = {
    Objectif.equilibre: ('r-grecque', Teinte.blanc),
    Objectif.perteDePoids: ('r-salade-pois-chiches', Teinte.miel),
    Objectif.priseDeMuscle: ('r-poulet-saute', Teinte.cobalt),
    Objectif.glycemie: ('r-lentilles', Teinte.miel),
  };

  @override
  Map<String, dynamic> reponses() => {'objectif': _objectif};

  @override
  Widget build(BuildContext context) {
    final depot = context.read<DepotDonnees>();
    return Column(
      spacing: 12,
      children: [
        for (final MapEntry(key: o, value: (id, teinte)) in _plats.entries)
          Option(
            key: Key('objectif-${o.name}'),
            titre: o.libelle,
            detail: o.description,
            selectionnee: _objectif == o,
            onTap: () => setState(() => _objectif = o),
            debut: Plat(recette: depot.recette(id), teinte: teinte, taille: 80),
          ),
        if (_objectif == Objectif.glycemie)
          const Info(
            key: Key('avertissement-medecin'),
            ton: TonInfo.attention,
            icone: LucideIcons.stethoscope,
            child: Text('Si vous suivez un traitement, parlez-en à votre médecin. '
                'Dbarti ne remplace pas un avis médical.'),
          ),
      ],
    );
  }
}
