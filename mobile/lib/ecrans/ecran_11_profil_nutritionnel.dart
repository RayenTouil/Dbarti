// Écran 11 — Besoin calculé : calories, trois bocaux, résumé du profil.
// Le calcul est une formule (Mifflin-St Jeor), pas l'IA : le même profil donne le même résultat.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../composants/boutons.dart';
import '../composants/ecran_glacure.dart';
import '../composants/elements.dart';
import '../modeles/profil_nutritionnel.dart';
import '../outils/format.dart';
import '../services/service_authentification.dart';
import '../services/service_profil.dart';
import '../theme/couleurs.dart';
import '../theme/typographie.dart';
import 'ecran_12_generation.dart';
import 'ecran_questionnaire.dart';

class EcranProfilNutritionnel extends StatelessWidget {
  const EcranProfilNutritionnel({super.key});

  void _generer(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranGeneration()));

  Future<void> _modifier(BuildContext context, int etape) async {
    context.read<ServiceProfil>().demarrer();
    await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => EcranQuestionnaire(etapeAModifier: etape)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ServiceAuthentification>().utilisateurCourant?.profil;
    if (p == null) return const Scaffold();
    return Scaffold(
      body: EcranGlacure(
        teinte: Teinte.miel,
        titre: '${formaterEntier(p.besoinKcal)} kcal',
        tailleTitre: 56,
        sousTitre: const Text('par jour'),
        pied: [
          Bouton(key: const Key('bouton-generer'), libelle: 'Préparer ma semaine', onPressed: () => _generer(context)),
          Text('Dbarti ne remplace pas un avis médical.', textAlign: TextAlign.center, style: Textes.aide),
        ],
        children: [
          _bocaux(p),
          Bloc(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            child: Column(
              children: [
                LigneReglage(
                  titre: 'Table',
                  valeur: '${p.nbPersonnes} pers. · ${formaterEntier((p.budgetHebdoDT ?? 0).round())} DT',
                  onTap: () => _modifier(context, 5),
                ),
                LigneReglage(titre: 'Sans', valeur: resumeExclus(p), onTap: () => _modifier(context, 3)),
                LigneReglage(
                  titre: 'Appareils',
                  valeur: '${p.equipements.length}',
                  onTap: () => _modifier(context, 6),
                  derniere: true,
                ),
              ],
            ),
          ),
          Text('Calculé avec l’âge, la taille, le poids et l’activité (formule de Mifflin-St Jeor).', style: Textes.aide),
        ],
      ),
    );
  }

  Widget _bocaux(ProfilNutritionnel p) {
    final (partP, partG, partL) = ProfilNutritionnel.repartitionMacros[p.objectif]!;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (nom, g, part, teinte) in [
          ('protéines', p.proteinesG, partP, Teinte.piment),
          ('glucides', p.glucidesG, partG, Teinte.miel),
          ('lipides', p.lipidesG, partL, Teinte.cobalt),
        ])
          Expanded(
            child: Column(
              children: [
                Bocal(part: part / 100, teinte: teinte),
                const SizedBox(height: 8),
                Text('$g g', style: Textes.titre(24)),
                Text('$nom, $part %', textAlign: TextAlign.center, style: Textes.aide),
              ],
            ),
          ),
      ],
    );
  }
}

/// « arachides, aubergine » ou « rien ».
String resumeExclus(ProfilNutritionnel p) {
  final l = [for (final a in p.allergies) a.libelle.toLowerCase(), for (final i in p.exclus) i.nom.toLowerCase()];
  return l.isEmpty ? 'rien' : l.join(', ');
}
