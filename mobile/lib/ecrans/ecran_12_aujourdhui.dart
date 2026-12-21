// Écran 12 — Accueil : le plat du moment en grand. Les 7 jours sont à un appui.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/coulee.dart';
import '../composants/ecran_glacure.dart';
import '../composants/elements.dart';
import '../composants/mouvement.dart';
import '../modeles/enumerations.dart';
import '../modeles/planning_semaine.dart';
import '../modeles/repas.dart';
import '../outils/format.dart';
import '../outils/horloge.dart';
import '../services/service_authentification.dart';
import '../services/service_frigo.dart';
import '../services/service_planning.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';
import 'coquille_onglets.dart';
import 'ecran_12_generation.dart';
import 'ecran_12_semaine.dart';
import 'ecran_13_remplacer_repas.dart';
import 'ecran_14_recette.dart';
import 'ecran_20_frigo.dart' show libelleLimite;

/// Matin avant 11 h, midi avant 16 h, puis soir.
TypeRepas momentDe(DateTime t) =>
    t.hour < 11 ? TypeRepas.petitDejeuner : (t.hour < 16 ? TypeRepas.dejeuner : TypeRepas.diner);

const _nomsMoments = ['Matin', 'Midi', 'Soir'];
const _gouttes = [
  [34.0, 70.0, 26.0, 54.0, 18.0, 44.0],
  [26.0, 50.0, 84.0, 22.0, 60.0, 30.0],
  [48.0, 20.0, 66.0, 34.0, 80.0, 24.0],
];

class EcranAujourdhui extends StatefulWidget {
  const EcranAujourdhui({super.key});

  @override
  State<EcranAujourdhui> createState() => _EcranAujourdhuiState();
}

class _EcranAujourdhuiState extends State<EcranAujourdhui> {
  late TypeRepas _moment = momentDe(maintenant());

  void _ouvrir(Widget ecran) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ecran));

  @override
  Widget build(BuildContext context) {
    final u = context.watch<ServiceAuthentification>().utilisateurCourant;
    final service = context.watch<ServicePlanning>();
    if (u == null) return const SizedBox();
    final prenom = u.nomComplet.split(' ').first;
    final p = service.planning;
    return p == null ? _vide(prenom, service.erreur) : _accueil(prenom, p, service.depassement);
  }

  Widget _vide(String prenom, String? erreur) => EcranGlacure(
        teinte: Teinte.vert,
        titre: 'Bonjour $prenom',
        basLibre: Espaces.sousNavigation,
        children: [
          const Center(child: Assiette(teinte: Teinte.miel, taille: 200)),
          if (erreur != null) Info(key: const Key('erreur-planning'), ton: TonInfo.erreur, child: Text(erreur)),
          Text('Votre semaine n’est pas encore préparée.', style: Textes.texte(16.5)),
          Bouton(libelle: 'Préparer ma semaine', onPressed: () => _ouvrir(const EcranGeneration())),
        ],
      );

  Widget _accueil(String prenom, PlanningSemaine p, Depassement? depassement) {
    final aujourdhui = jourSeul(maintenant());
    final ecart = aujourdhui.difference(p.dateDebut).inDays;
    final repas = p.repasDuJour(ecart >= 0 && ecart < 7 ? aujourdhui : p.dateDebut);
    final choisi = repas.firstWhere((r) => r.type == _moment);
    return ListView(
      padding: const EdgeInsets.only(bottom: Espaces.sousNavigation),
      children: [
        _entete(prenom, choisi, Teinte.tour(_moment.index)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Espaces.marge),
          child: Column(
            spacing: 14,
            children: [
              _titre(choisi),
              _actions(choisi),
              _moments(repas),
              _aFinir(),
              if (ecart >= 7)
                Info(
                  ton: TonInfo.attention,
                  action: Lien(libelle: 'Préparer la suivante', onPressed: () => _ouvrir(const EcranGeneration())),
                  child: const Text('Cette semaine est terminée.'),
                ),
              _journee(p, repas.first.jour),
              _courses(p),
              if (depassement != null) _alerteBudget(depassement),
            ],
          ),
        ),
      ],
    );
  }

  Widget _entete(String prenom, Repas r, Teinte teinte) {
    final taille = (MediaQuery.sizeOf(context).width * .74).clamp(200.0, 320.0);
    return Coulee(
      teinte: teinte,
      depasse: taille * .42,
      gouttes: _gouttes[r.type.index],
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text('${maintenant().hour < 18 ? 'Bonjour' : 'Bonsoir'} $prenom',
                      style: Textes.titre(30, couleur: teinte.texte)),
                ),
                TextButton(
                  key: const Key('voir-7-jours'),
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: .24),
                    foregroundColor: teinte.texte,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => _ouvrir(const EcranSemaine()),
                  child: const Text('7 jours'),
                ),
              ],
            ),
          ),
          _platDuMoment(r, taille),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _platDuMoment(Repas r, double taille) => Semantics(
        button: true,
        label: 'Voir la recette',
        child: GestureDetector(
          key: const Key('plat-du-moment'),
          onTap: () => _ouvrir(EcranRecette.duRepas(r)),
          child: Roule(
            key: ValueKey(r.recette.id),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Plat(
                  recette: r.recette,
                  teinte: r.type == TypeRepas.petitDejeuner ? Teinte.cobalt : Teinte.miel,
                  taille: taille,
                ),
                if (r.accompagnement case final a?)
                  Positioned(
                    right: -taille * .12,
                    bottom: -taille * .02,
                    child: Plat(recette: a, teinte: Teinte.blanc, taille: taille * .4),
                  ),
              ],
            ),
          ),
        ),
      );

  Widget _titre(Repas r) {
    final adaptations = [for (final a in r.adaptations) titreAdaptation(a)];
    return Column(
      children: [
        Text(r.recette.titre, textAlign: TextAlign.center, style: Textes.titre(27)),
        if (r.accompagnement case final a?)
          Lien(
            key: const Key('accompagnement'),
            libelle: '+ ${a.titre}',
            onPressed: () => _ouvrir(EcranRecette(recette: a, portions: r.portions, part: r.part)),
          ),
        const SizedBox(height: 4),
        Text(
          [
            '${r.recette.tempsPreparationMin} min',
            '${r.portions} pers.',
            '${r.kcal} kcal',
            ?r.assiette,
          ].join(' · '),
          textAlign: TextAlign.center,
          style: Textes.texte(16, couleur: Couleurs.doux),
        ),
        if (adaptations.isNotEmpty)
          Text(
            adaptations.join(' · '),
            textAlign: TextAlign.center,
            style: Textes.texte(15, fort: true, couleur: Couleurs.vertFonce),
          ),
      ],
    );
  }

  Widget _actions(Repas r) => Row(
        spacing: 12,
        children: [
          Expanded(
            child: Bouton(
              key: const Key('voir-recette'),
              libelle: 'Cuisiner',
              onPressed: () => _ouvrir(EcranRecette.duRepas(r)),
            ),
          ),
          BoutonRond(
            key: const Key('remplacer'),
            icone: LucideIcons.refreshCw,
            nom: 'Remplacer ce plat',
            onPressed: () => afficherRemplacement(context, r),
          ),
        ],
      );

  Widget _moments(List<Repas> repas) => Row(
        spacing: 8,
        children: [for (final r in repas) Expanded(child: _moment1(r))],
      );

  Widget _moment1(Repas r) => Semantics(
        selected: r.type == _moment,
        button: true,
        child: Material(
          color: r.type == _moment ? Couleurs.blanc : Couleurs.creux,
          borderRadius: BorderRadius.circular(34),
          child: InkWell(
            key: Key('moment-${r.type.name}'),
            borderRadius: BorderRadius.circular(34),
            onTap: () => setState(() => _moment = r.type),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                spacing: 5,
                children: [
                  Plat(recette: r.recette, teinte: Teinte.blanc, taille: 46),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(_nomsMoments[r.type.index], style: Textes.texte(14.5, fort: true)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  /// Ce qui doit être fini vite : un appui ouvre le frigo.
  Widget _aFinir() {
    final presses = context.watch<ServiceFrigo>().aFinirVite();
    if (presses.isEmpty) return const SizedBox.shrink();
    final jour = maintenant();
    return Info(
      key: const Key('alerte-frigo'),
      ton: TonInfo.attention,
      icone: LucideIcons.refrigerator,
      action: Lien(libelle: 'Voir mon frigo', onPressed: () => context.read<NavigationOnglets>().aller(Onglet.frigo)),
      child: Text('À finir vite : ${presses.take(3).map((a) => '${a.ingredient.nom.toLowerCase()} (${libelleLimite(a, jour).toLowerCase()})').join(', ')}'
          '${presses.length > 3 ? '…' : '.'}'),
    );
  }

  /// Ce que la journée apporte, face aux besoins du profil.
  Widget _journee(PlanningSemaine p, DateTime jour) {
    final profil = context.read<ServiceAuthentification>().utilisateurCourant?.profil;
    if (profil == null) return const SizedBox.shrink();
    Widget ligne(String nom, int valeur, int cible, String unite, Teinte teinte) => Column(
          spacing: 4,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Text(nom, style: Textes.corpsFort),
                  Text('${formaterEntier(valeur)} / ${formaterEntier(cible)} $unite', style: Textes.doux),
                ],
              ),
            ),
            Jauge(part: cible == 0 ? 0 : valeur / cible, teinte: teinte),
          ],
        );
    return Bloc(
      key: const Key('bilan-jour'),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: Column(
        spacing: 10,
        children: [
          ligne('Énergie du jour', p.kcalDuJour(jour), profil.besoinKcal, 'kcal', Teinte.miel),
          ligne('Protéines', p.nutrimentsDuJour(jour).proteines.round(), profil.proteinesG, 'g', Teinte.vert),
        ],
      ),
    );
  }

  Widget _courses(PlanningSemaine p) {
    final cout = p.coutEstime();
    final budget = context.read<ServiceAuthentification>().utilisateurCourant?.profil?.budgetHebdoDT ?? 0;
    return Bloc(
      key: const Key('carte-panier'),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      onTap: () => context.read<NavigationOnglets>().aller(Onglet.courses),
      child: Column(
        spacing: 8,
        children: [
          Row(
            children: [
              Expanded(child: Text('Courses', style: Textes.corpsFort)),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(formaterDT(cout), style: Textes.titre(23))),
              ),
            ],
          ),
          Jauge(part: budget == 0 ? 0 : cout / budget, teinte: cout > budget ? Teinte.piment : Teinte.vert),
        ],
      ),
    );
  }

  Widget _alerteBudget(Depassement d) => Info(
        key: const Key('depassement'),
        ton: TonInfo.attention,
        child: Text('Le panier dépasse votre budget de ${formaterDT(d.ecart)}. '
            'Plats les plus chers : ${d.plusChers.map((r) => r.recette.titre).join(', ')}.'),
      );
}
