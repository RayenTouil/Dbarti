// Écran 10 — Analyse par l'agent IA.
// L'attente est expliquée étape par étape (fait, en cours, à venir) ; le calcul des calories
// est fait par une formule, et c'est dit ; l'analyse est annulable (contrôle explicite).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/ecran_glacure.dart';
import '../composants/formulaire.dart';
import '../donnees/depot_donnees.dart';
import '../modeles/enumerations.dart';
import '../modeles/profil_nutritionnel.dart';
import '../outils/format.dart';
import '../services/service_authentification.dart';
import '../theme/couleurs.dart';
import '../theme/typographie.dart';
import 'ecran_11_profil_nutritionnel.dart';

class EcranAnalyseIA extends StatefulWidget {
  const EcranAnalyseIA({super.key});

  static const duree = Duration(milliseconds: 2600);

  @override
  State<EcranAnalyseIA> createState() => _EcranAnalyseIAState();
}

class _EcranAnalyseIAState extends State<EcranAnalyseIA> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: EcranAnalyseIA.duree)
    ..addListener(() => setState(() {}))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const EcranProfilNutritionnel()),
        );
      }
    })
    ..forward();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  List<(String, String)> _etapes(ProfilNutritionnel p) {
    final exclus = [
      for (final a in p.allergies) a.libelle.toLowerCase(),
      for (final i in p.exclus) i.nom.toLowerCase(),
    ];
    final appareils = [for (final e in p.equipements) 'votre ${e.type.nomCourt}'];
    String liste(List<String> l, String et) =>
        l.length <= 1 ? l.join() : '${l.sublist(0, l.length - 1).join(', ')} $et ${l.last}';
    final regime = p.regime == Regime.aucun ? '' : ' · régime ${p.regime.libelle.toLowerCase()}';
    return [
      ('Besoin calorique calculé', 'Formule de Mifflin-St Jeor : ${formaterEntier(p.besoinKcal)} kcal par jour'),
      (
        'Contraintes appliquées',
        exclus.isEmpty ? 'Aucune allergie ni exclusion$regime' : 'Sans ${liste(exclus, 'ni')}$regime',
      ),
      ('Choix des recettes', 'Compatibles avec ${liste(appareils, 'et')}'),
      ('Calcul du panier', 'Prix ${p.enseigne?.nom ?? ''}, budget ${formaterEntier((p.budgetHebdoDT ?? 0).round())} DT'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.read<ServiceAuthentification>().utilisateurCourant?.profil;
    final etapes = p == null ? <(String, String)>[] : _etapes(p);
    final avance = _anim.value * (etapes.length + 0.6);
    final plat = Plat(recette: context.read<DepotDonnees>().recette('r-mechouia'), teinte: Teinte.miel, taille: 210);
    return Scaffold(
      body: EcranGlacure(
        teinte: Teinte.vert,
        titre: 'On calcule vos besoins',
        pied: [Lien(libelle: 'Annuler', onPressed: () => Navigator.of(context).pop())],
        children: [
          Center(
            child: MediaQuery.disableAnimationsOf(context)
                ? plat
                : Transform.rotate(angle: _anim.value * math.pi * .7, child: plat),
          ),
          for (final (i, (titre, detail)) in etapes.indexed) _etape(titre, detail, fait: avance >= i + 1),
        ],
      ),
    );
  }

  Widget _etape(String titre, String detail, {required bool fait}) => Row(
        spacing: 14,
        children: [
          Pastille(cochee: fait),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(titre, style: Textes.corpsFort), Text(detail, style: Textes.aide)],
            ),
          ),
        ],
      );
}
