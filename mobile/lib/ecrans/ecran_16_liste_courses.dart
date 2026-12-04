// Écran 16 — Liste de courses chiffrée (séquence 5) : total, reste du budget, articles par rayon.
// « Déjà à la maison » : barré, retiré du total, réversible en un appui.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../composants/boutons.dart';
import '../composants/coulee.dart';
import '../composants/ecran_glacure.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../modeles/article_course.dart';
import '../modeles/liste_courses.dart';
import '../outils/format.dart';
import '../outils/horloge.dart';
import '../services/service_authentification.dart';
import '../services/service_courses.dart';
import '../services/service_planning.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';
import 'ecran_17_achat.dart';

class EcranListeCourses extends StatefulWidget {
  const EcranListeCourses({super.key});

  @override
  State<EcranListeCourses> createState() => _EcranListeCoursesState();
}

class _EcranListeCoursesState extends State<EcranListeCourses> {
  @override
  void initState() {
    super.initState();
    // 1-2 : ouvrir l'onglet « Courses » → genererListe(planning)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final planning = context.read<ServicePlanning>().planning;
      if (planning != null) context.read<ServiceCourses>().genererListe(planning);
    });
  }

  @override
  Widget build(BuildContext context) {
    final courses = context.watch<ServiceCourses>();
    final liste = courses.liste;
    if (context.watch<ServicePlanning>().planning == null) {
      return EcranGlacure(
        teinte: Teinte.vert,
        titre: 'Courses',
        basLibre: Espaces.sousNavigation,
        children: [
          Text('Préparez d’abord votre semaine : la liste se remplit toute seule.', style: Textes.texte(16.5)),
        ],
      );
    }
    if (liste == null) return const Center(child: CircularProgressIndicator());
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.only(bottom: Espaces.sousNavigation + 84),
          children: [
            _entete(liste, courses.budget),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Espaces.marge),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  _reste(liste.resteBudget(courses.budget), courses.budget),
                  Text('Touchez ce que vous avez déjà. Prix de démonstration.', style: Textes.aide),
                  if (courses.prixIndicatifs) _prixIndicatifs(liste),
                  for (final MapEntry(key: rayon, value: articles) in liste.articlesParRayon().entries)
                    _rayon(rayon, articles, courses),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          left: Espaces.marge,
          right: Espaces.marge,
          bottom: Espaces.sousNavigation - 4,
          child: Bouton(
            key: const Key('bouton-faire-courses'),
            libelle: 'Faire mes courses',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranAchat())),
          ),
        ),
      ],
    );
  }

  Widget _entete(ListeCourses liste, double budget) {
    final teinte = liste.resteBudget(budget) >= 0 ? Teinte.vert : Teinte.piment;
    final enseigne = context.watch<ServiceAuthentification>().utilisateurCourant?.profil?.enseigne;
    return Coulee(
      teinte: teinte,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              children: [
                Expanded(child: Text('Courses', style: Textes.titre(26, couleur: teinte.texte))),
                Text(enseigne?.nom ?? '', style: Textes.texte(15, couleur: teinte.texte)),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(formaterDT(liste.totalDT),
                  key: const Key('total-liste'), style: Textes.titre(48, couleur: teinte.texte)),
            ),
            Jauge(
              part: budget == 0 ? 0 : liste.totalDT / budget,
              teinte: Teinte.miel,
              fond: Colors.white.withValues(alpha: .28),
            ),
          ],
        ),
      ),
    );
  }

  Widget _reste(double reste, double budget) => Text(
        reste >= 0
            ? 'Il reste ${formaterDT(reste)} sur ${formaterEntier(budget.round())}'
            : '${formaterDT(-reste)} au-dessus du budget',
        key: const Key('reste-budget'),
        style: Textes.texte(16.5, fort: true, couleur: reste >= 0 ? Couleurs.vertFonce : Couleurs.erreur),
      );

  Widget _prixIndicatifs(ListeCourses liste) {
    final jours = maintenant().difference(liste.catalogue.dateMiseAJour).inDays;
    return Info(
      key: const Key('prix-indicatifs'),
      ton: TonInfo.attention,
      child: Text('Prix indicatifs : pas de mise à jour depuis $jours jours.'),
    );
  }

  Widget _rayon(String nom, List<ArticleCourse> articles, ServiceCourses courses) => Bloc(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text(nom, style: Textes.titre(20))),
            for (final a in articles)
              _LigneArticle(
                article: a,
                derniere: a == articles.last,
                onTap: () => courses.marquerArticle(a), // 19-20 : cocher → marquerArticle(article)
              ),
          ],
        ),
      );
}

class _LigneArticle extends StatelessWidget {
  const _LigneArticle({required this.article, required this.onTap, required this.derniere});
  final ArticleCourse article;
  final VoidCallback onTap;
  final bool derniere;

  String get _detail {
    final a = article;
    if (a.dejaALaMaison) return 'Déjà à la maison';
    if (a.aAcheterAilleurs()) return 'À acheter ailleurs · ${formaterQuantite(a.quantite, a.unite)}';
    final p = a.produit!, n = a.nbConditionnements;
    if (n <= 1) return p.vendu;
    if (p.vendu != p.conditionnement || !p.conditionnement.startsWith('1 ')) return '$n × ${p.vendu}';
    return formaterQuantite(p.contenu.quantite * n, p.contenu.unite);
  }

  @override
  Widget build(BuildContext context) {
    final a = article;
    final barre = a.dejaALaMaison ? TextDecoration.lineThrough : null;
    return Semantics(
      checked: a.dejaALaMaison,
      child: InkWell(
        key: Key('article-${a.ingredient.id}'),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(border: derniere ? null : const Border(bottom: BorderSide(color: Couleurs.trait))),
          child: Row(
            spacing: 12,
            children: [
              Pastille(cochee: a.dejaALaMaison),
              if (a.produit?.photoUrl ?? a.ingredient.photoUrl case final photo?)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(photo, width: 44, height: 44, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(width: 44)),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.produit?.libelle ?? a.ingredient.nom, style: Textes.corps.copyWith(decoration: barre)),
                    Text(_detail, style: Textes.aide),
                  ],
                ),
              ),
              Text(
                a.aAcheterAilleurs() ? '?' : formaterDT(a.prixDT, unite: false),
                style: Textes.corpsFort.copyWith(decoration: barre),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
