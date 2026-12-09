// Écran 00 — Introduction au premier lancement : six pages, chacune coule dans son émail.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/coulee.dart';
import '../composants/logo.dart';
import '../composants/mouvement.dart';
import '../donnees/depot_donnees.dart';
import '../modeles/recette.dart';
import '../outils/format.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';
import 'ecran_01_bienvenue.dart';

class _Page {
  const _Page(this.teinte, this.titre, this.texte, this.gouttes);
  final Teinte teinte;
  final String titre;
  final String texte;
  final List<double> gouttes;
}

const _pages = [
  _Page(Teinte.cobalt, 'Bienvenue chez Dbarti', 'Les repas de toute la semaine, pour toute ta famille, prêts à cuisiner.',
      [40, 88, 30, 64, 22, 52]),
  _Page(Teinte.miel, 'Dis-nous qui mange à ta table',
      'Combien vous êtes, ce que vous aimez, vos allergies et ton budget : quelques questions, une seule fois.',
      [26, 64, 34, 12, 48, 20]),
  _Page(Teinte.vert, 'On compose ta semaine', '21 repas équilibrés : un vrai plat à midi et le soir, et le petit-déjeuner.',
      [52, 20, 70, 34, 18, 60]),
  _Page(Teinte.cobalt, 'Sans risque pour tes allergies',
      'Chaque plat est vérifié : un aliment interdit n’arrive jamais dans ton assiette.', [30, 58, 18, 76, 40, 24]),
  _Page(Teinte.miel, 'Cuisine pas à pas', 'Des étapes claires, le feu à régler et le minuteur quand il le faut.',
      [64, 26, 44, 16, 58, 30]),
  _Page(Teinte.vert, 'Ta liste de courses en dinars', 'Tout ce qu’il faut acheter, rangé par rayon, avec le total.',
      [20, 48, 84, 28, 50, 36]),
];

class EcranIntro extends StatefulWidget {
  const EcranIntro({super.key, required this.fini});

  /// Appelée quand l'introduction est vue (Passer ou Commencer) : elle ne revient plus.
  final Future<void> Function() fini;

  static const nombreDePages = 6;

  @override
  State<EcranIntro> createState() => _EcranIntroState();
}

class _EcranIntroState extends State<EcranIntro> {
  final _pages0 = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages0.dispose();
    super.dispose();
  }

  Future<void> _terminer() async {
    await widget.fini();
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const EcranBienvenue()));
  }

  void _suivant() {
    if (_page == _pages.length - 1) {
      _terminer();
    } else {
      _pages0.nextPage(
        duration: MediaQuery.disableAnimationsOf(context) ? const Duration(milliseconds: 1) : const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final derniere = _page == _pages.length - 1;
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pages0,
              itemCount: _pages.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (_, i) => _PageIntro(index: i, passer: _terminer),
            ),
          ),
          PiedFixe(children: [
            _Points(page: _page),
            Bouton(
              key: const Key('intro-suivant'),
              libelle: derniere ? 'Commencer' : 'Suivant',
              onPressed: _suivant,
            ),
          ]),
        ],
      ),
    );
  }
}

class _PageIntro extends StatelessWidget {
  const _PageIntro({required this.index, required this.passer});
  final int index;
  final VoidCallback passer;

  @override
  Widget build(BuildContext context) {
    final p = _pages[index];
    final largeur = MediaQuery.sizeOf(context).width;
    final scene = (largeur * .7).clamp(220.0, 330.0);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Coulee(
          teinte: p.teinte,
          gouttes: p.gouttes,
          depasse: scene * .42,
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 12, 0),
                  child: TextButton(
                    key: const Key('intro-passer'),
                    style: TextButton.styleFrom(
                      foregroundColor: p.teinte.texte,
                      backgroundColor: Colors.white.withValues(alpha: .22),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: passer,
                    child: const Text('Passer'),
                  ),
                ),
              ),
              SizedBox(height: scene + 24, child: Center(child: _scene(context, scene))),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Espaces.marge, 18, Espaces.marge, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Semantics(header: true, child: Text(p.titre, style: Textes.titre(31))),
              Text(p.texte, style: Textes.texte(17, couleur: Couleurs.doux)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _scene(BuildContext context, double taille) => ExcludeSemantics(
        child: switch (index) {
          0 => Roule(child: AssietteDbarti(taille: taille)),
          1 => _Table(taille: taille),
          2 => _Semaine(taille: taille),
          3 => _Verifie(taille: taille),
          4 => _Minuteur(taille: taille),
          _ => _Courses(taille: taille),
        },
      );
}

/// Les couverts posés un à un autour du plat du jour.
class _Table extends StatelessWidget {
  const _Table({required this.taille});
  final double taille;

  @override
  Widget build(BuildContext context) {
    final plat = context.read<DepotDonnees>().recette('r-ojja');
    const n = 4;
    final petite = taille * .3;
    return SizedBox.square(
      dimension: taille,
      child: Stack(
        children: [
          Center(child: Pose(child: Plat(recette: plat, teinte: Teinte.cobalt, taille: taille * .56))),
          for (var i = 0; i < n; i++)
            Align(
              alignment: Alignment(math.cos(i * math.pi / 2 - math.pi / 4), math.sin(i * math.pi / 2 - math.pi / 4)),
              child: _Decale(ordre: i + 1, child: Assiette(teinte: Teinte.blanc, taille: petite)),
            ),
        ],
      ),
    );
  }
}

/// Les 21 plats de la semaine se posent, jour après jour.
class _Semaine extends StatelessWidget {
  const _Semaine({required this.taille});
  final double taille;

  @override
  Widget build(BuildContext context) {
    final recettes = [for (final r in context.read<DepotDonnees>().recettes) if (r.photoUrl.isNotEmpty) r];
    // Sept jours en colonnes, trois repas en rangées : la semaine se remplit jour après jour.
    final cote = taille * 1.3 / 7;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var jour = 0; jour < 7; jour++)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var repas = 0; repas < 3; repas++)
                _Decale(
                  ordre: jour * 3 + repas,
                  pas: 40,
                  child: Plat(recette: recettes[(jour * 3 + repas) % recettes.length], teinte: Teinte.blanc, taille: cote),
                ),
            ],
          ),
      ],
    );
  }
}

/// Un plat vérifié : le cachet vert se pose sur l'assiette.
class _Verifie extends StatelessWidget {
  const _Verifie({required this.taille});
  final double taille;

  @override
  Widget build(BuildContext context) {
    final Recette plat = context.read<DepotDonnees>().recette('r-curry');
    return SizedBox.square(
      dimension: taille,
      child: Stack(
        children: [
          Center(child: Roule(child: Plat(recette: plat, teinte: Teinte.miel, taille: taille * .9))),
          Align(
            alignment: const Alignment(.92, .82),
            child: _Decale(
              ordre: 5,
              child: Container(
                width: taille * .3,
                height: taille * .3,
                decoration: BoxDecoration(
                  color: Couleurs.vert,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: taille * .02),
                  boxShadow: const [BoxShadow(color: Color(0x552B1B13), blurRadius: 10, offset: Offset(0, 6))],
                ),
                child: Icon(LucideIcons.check, color: Colors.white, size: taille * .17),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Une étape et son minuteur qui tourne.
class _Minuteur extends StatelessWidget {
  const _Minuteur({required this.taille});
  final double taille;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: taille,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Assiette(teinte: Teinte.blanc, taille: taille),
            // Le minuteur de 12 minutes tourne : 12:00 → 09:00.
            Entree(
              duree: const Duration(milliseconds: 1600),
              courbe: Curves.linear,
              construire: (t, c) => CustomPaint(painter: _Anneau(1 - t / 4), child: c),
              child: SizedBox.square(dimension: taille * .62),
            ),
            Entree(
              duree: const Duration(milliseconds: 1600),
              courbe: Curves.linear,
              construire: (t, _) {
                final secondes = (720 - 180 * t).round();
                return Text(
                  '${secondes ~/ 60}:${(secondes % 60).toString().padLeft(2, '0')}',
                  textScaler: TextScaler.noScaling,
                  style: Textes.titre(taille * .16),
                );
              },
              child: const SizedBox(),
            ),
          ],
        ),
      );
}

/// Anneau du minuteur : [reste] est la part du temps qui reste.
class _Anneau extends CustomPainter {
  _Anneau(this.reste);
  final double reste;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromLTWH(0, 0, s.width, s.height).deflate(s.width * .04);
    final trait = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * .08
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawArc(r, 0, 2 * math.pi, false, trait..color = Couleurs.creux)
      ..drawArc(r, -math.pi / 2, 2 * math.pi * reste, false, trait..color = Couleurs.miel);
  }

  @override
  bool shouldRepaint(_Anneau old) => old.reste != reste;
}

/// Trois articles du vrai catalogue, et le total qui monte.
class _Courses extends StatelessWidget {
  const _Courses({required this.taille});
  final double taille;

  @override
  Widget build(BuildContext context) {
    final produits = context.read<DepotDonnees>().enseignes.first.catalogue.produits.take(3).toList();
    final total = produits.fold(0.0, (s, p) => s + p.prixDT);
    return Container(
      width: taille * 1.15,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(color: Couleurs.blanc, borderRadius: BorderRadius.circular(26), boxShadow: ombreBloc),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          for (final (i, p) in produits.indexed)
            _Decale(
              ordre: i,
              child: Row(
                children: [
                  Expanded(child: Text(p.libelle, maxLines: 1, overflow: TextOverflow.ellipsis, style: Textes.corps)),
                  Text(formaterDT(p.prixDT), style: Textes.corpsFort),
                ],
              ),
            ),
          const Divider(height: 8),
          Row(
            children: [
              Expanded(child: Text('Total', style: Textes.corpsFort)),
              Entree(
                duree: const Duration(milliseconds: 1200),
                construire: (t, _) => Text(formaterDT(total * t), style: Textes.titre(24)),
                child: const SizedBox(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// [Pose] après un court délai, pour que les éléments d'un groupe arrivent l'un après l'autre.
class _Decale extends StatelessWidget {
  const _Decale({required this.ordre, required this.child, this.pas = 60});
  final int ordre;
  final int pas;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final attente = 200 + ordre * pas;
    final total = attente + 420;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      builder: (_, v, c) {
        final t = Curves.easeOutBack.transform(((v * total - attente) / 420).clamp(0.0, 1.0));
        return Opacity(opacity: t.clamp(0.0, 1.0), child: Transform.scale(scale: .5 + .5 * t, child: c));
      },
      child: child,
    );
  }
}

/// Six points : celui de la page ouverte s'allonge.
class _Points extends StatelessWidget {
  const _Points({required this.page});
  final int page;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Page ${page + 1} sur ${EcranIntro.nombreDePages}',
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            for (var i = 0; i < EcranIntro.nombreDePages; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                width: i == page ? 26 : 9,
                height: 9,
                decoration: BoxDecoration(
                  color: i == page ? Couleurs.brun : Couleurs.traitFort,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
          ],
        ),
      );
}
