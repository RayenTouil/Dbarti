// Écran 18 — Profil : un seul profil par compte. Chaque réponse se modifie ; la semaine est revérifiée.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/coulee.dart';
import '../composants/elements.dart';
import '../modeles/profil_nutritionnel.dart';
import '../modeles/utilisateur.dart';
import '../outils/format.dart';
import '../services/service_authentification.dart';
import '../services/service_courses.dart';
import '../services/service_planning.dart';
import '../services/service_profil.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';
import 'a_propos.dart';
import 'ecran_01_bienvenue.dart';
import 'ecran_11_profil_nutritionnel.dart';
import 'ecran_questionnaire.dart';

class EcranProfil extends StatelessWidget {
  const EcranProfil({super.key});

  Future<void> _modifier(BuildContext context, int etape) async {
    context.read<ServiceProfil>().demarrer();
    final planning = context.read<ServicePlanning>();
    final messager = ScaffoldMessenger.of(context);
    final enregistre = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => EcranQuestionnaire(etapeAModifier: etape)));
    if (enregistre == true) messager.showSnackBar(SnackBar(content: Text(_bilan(planning))));
  }

  static String _bilan(ServicePlanning s) {
    if (s.erreur != null) return s.erreur!;
    if (s.planning == null) return 'Enregistré.';
    final n = s.platsRemplaces;
    if (n == 0) return 'Enregistré. La semaine convient toujours.';
    return 'Semaine revérifiée : $n plat${n > 1 ? 's' : ''} remplacé${n > 1 ? 's' : ''}.';
  }

  Future<void> _quitter(BuildContext context, Future<void> Function(ServiceAuthentification) action) async {
    final navigateur = Navigator.of(context);
    final auth = context.read<ServiceAuthentification>();
    await context.read<ServiceCourses>().oublierListeEnMemoire();
    await action(auth);
    navigateur.pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const EcranBienvenue()), (_) => false);
  }

  Future<void> _supprimer(BuildContext context) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        icon: const Icon(LucideIcons.trash2, color: Couleurs.erreur),
        title: const Text('Supprimer votre compte ?'),
        content: const Text('Votre profil, vos semaines et votre liste de courses seront effacés de ce téléphone. '
            'On ne peut pas revenir en arrière.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Garder mon compte')),
          TextButton(
            key: const Key('confirmer-suppression'),
            style: TextButton.styleFrom(foregroundColor: Couleurs.erreur),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirme != true || !context.mounted) return;
    await _quitter(context, (auth) => auth.supprimerCompte());
  }

  @override
  Widget build(BuildContext context) {
    final u = context.watch<ServiceAuthentification>().utilisateurCourant;
    final p = u?.profil;
    if (u == null || p == null) return const SizedBox();
    return ListView(
      padding: const EdgeInsets.only(bottom: Espaces.sousNavigation),
      children: [
        _entete(u, p),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Espaces.marge),
          child: Column(
            spacing: 12,
            children: [
              Bloc(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                child: Column(children: _lignes(context, p)),
              ),
              Bouton(
                libelle: 'Se déconnecter',
                teinte: Teinte.blanc,
                onPressed: () => _quitter(context, (auth) async => auth.seDeconnecter()),
              ),
              Lien(key: const Key('a-propos'), libelle: 'À propos et crédits', onPressed: () => afficherAPropos(context)),
              Lien(
                key: const Key('supprimer-compte'),
                libelle: 'Supprimer mon compte',
                couleur: Couleurs.erreur,
                onPressed: () => _supprimer(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _lignes(BuildContext context, ProfilNutritionnel p) {
    final lignes = [
      ('Corps', '${p.age} ans, ${p.tailleCm} cm, ${_kg(p.poidsKg!)} kg', 1),
      ('Objectif', p.objectif.libelle, 2),
      ('On ne mange pas', resumeExclus(p), 3),
      ('Goûts', '${p.pays} ${p.partPays} % · ${p.tempsMaxMinutes} min', 4),
      ('Table', '${p.nbPersonnes} pers. · ${formaterEntier((p.budgetHebdoDT ?? 0).round())} DT · ${p.enseigne?.nom ?? ''}', 5),
      ('Cuisine', '${p.equipements.length} appareil${p.equipements.length > 1 ? 's' : ''}', 6),
    ];
    return [
      for (final (titre, valeur, etape) in lignes)
        LigneReglage(
          key: Key('modifier-$etape'),
          titre: titre,
          valeur: valeur,
          onTap: () => _modifier(context, etape),
          derniere: etape == 6,
        ),
    ];
  }

  Widget _entete(Utilisateur u, ProfilNutritionnel p) => Coulee(
        teinte: Teinte.miel,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          child: Row(
            spacing: 14,
            children: [
              Assiette(
                teinte: Teinte.vert,
                taille: 84,
                child: Text(
                  u.nomComplet.isEmpty ? '?' : u.nomComplet[0].toUpperCase(),
                  style: Textes.titre(36, couleur: Colors.white),
                  textScaler: TextScaler.noScaling,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(u.nomComplet, style: Textes.titre(26)),
                    Text('${formaterEntier(p.besoinKcal)} kcal par jour', style: Textes.texte(15.5)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  static String _kg(double v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toString().replaceAll('.', ',');
}
