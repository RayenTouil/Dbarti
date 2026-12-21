// Écran 20 — Mon frigo : ce qu'il y a à la maison (frigo, congélateur, placard), ce qui est à finir vite,
// et ce qu'on peut cuisiner avec. Les courses le remplissent, la cuisine le vide.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/ecran_glacure.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../donnees/depot_donnees.dart';
import '../modeles/frigo.dart';
import '../modeles/ingredient.dart';
import '../modeles/recette.dart';
import '../outils/format.dart';
import '../outils/horloge.dart';
import '../outils/recherche.dart';
import '../services/service_authentification.dart';
import '../services/service_frigo.dart';
import '../services/service_planning.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';
import 'ecran_14_recette.dart';

/// « Avant demain », « Avant jeudi 26 », « Dépassé ».
String libelleLimite(ArticleFrigo a, DateTime aujourdhui) {
  final j = a.joursRestants(aujourdhui);
  if (j == null) return 'Se garde';
  if (j < 0) return 'Date dépassée';
  if (j == 0) return 'À finir aujourd’hui';
  if (j == 1) return 'Avant demain soir';
  if (j < 7) return 'Avant ${formaterJour(a.limite!)}';
  return 'Avant le ${a.limite!.day} ${mois[a.limite!.month - 1]}';
}

Color couleurLimite(ArticleFrigo a, DateTime aujourdhui) => switch (a.joursRestants(aujourdhui)) {
      final j? when j <= 1 => Couleurs.erreur,
      final j? when j <= 3 => Couleurs.mielFonce,
      _ => Couleurs.doux,
    };

class EcranFrigo extends StatefulWidget {
  const EcranFrigo({super.key});

  @override
  State<EcranFrigo> createState() => _EcranFrigoState();
}

class _EcranFrigoState extends State<EcranFrigo> {
  List<Recette>? _sures;

  @override
  void initState() {
    super.initState();
    _chargerSures();
  }

  Future<void> _chargerSures() async {
    final p = context.read<ServiceAuthentification>().utilisateurCourant?.profil;
    if (p == null) return;
    final sures = await context.read<ServicePlanning>().recettesSures(p);
    if (mounted) setState(() => _sures = sures);
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<ServiceFrigo>();
    final frigo = service.frigo;
    final aujourdhui = maintenant();
    final presses = service.aFinirVite();
    final idees = _sures == null ? const <IdeeFrigo>[] : service.idees(_sures!);
    return EcranGlacure(
      teinte: Teinte.cobalt,
      titre: 'Mon frigo',
      sousTitre: Text(frigo.estVide
          ? 'Rien ne se perd.'
          : '${frigo.articles.length} aliment${frigo.articles.length > 1 ? 's' : ''}'
              '${presses.isEmpty ? '' : ' · ${presses.length} à finir vite'}'),
      basLibre: Espaces.sousNavigation,
      children: [
        Bouton(
          key: const Key('ajouter-aliment'),
          libelle: 'Ajouter un aliment',
          onPressed: () => ouvrirAjoutFrigo(context),
        ),
        if (frigo.estVide) _vide(),
        if (presses.isNotEmpty) ...[
          _titre('À finir vite'),
          Bloc(
            key: const Key('a-finir-vite'),
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: Column(children: [for (final a in presses) _LigneFrigo(article: a, derniere: a == presses.last, cle: 'vite-${a.ingredient.id}')]),
          ),
        ],
        if (idees.isNotEmpty) ...[
          _titre('À cuisiner avec'),
          for (final i in idees) _idee(i),
        ],
        for (final r in Rangement.values)
          if (frigo.articles.where((a) => a.rangement == r).toList() case final l when l.isNotEmpty) ...[
            _titre(r.libelle),
            Bloc(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Column(children: [for (final a in l) _LigneFrigo(article: a, derniere: a == l.last)]),
            ),
          ],
        if (frigo.cuisineCeMois(aujourdhui) > 0 || frigo.jeteCeMois(aujourdhui) > 0)
          Info(
            key: const Key('bilan-frigo'),
            icone: LucideIcons.recycle,
            child: Text('Ce mois-ci : ${formaterDT(frigo.cuisineCeMois(aujourdhui))} cuisinés depuis le frigo'
                '${frigo.jeteCeMois(aujourdhui) > 0 ? ', ${formaterDT(frigo.jeteCeMois(aujourdhui))} jetés' : ', rien de jeté'}.'),
          ),
      ],
    );
  }

  Widget _titre(String t) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Semantics(header: true, child: Text(t, style: Textes.titre(22))),
      );

  Widget _vide() => Bloc(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            const Center(child: Assiette(teinte: Teinte.cobalt, taille: 130, child: Icon(LucideIcons.refrigerator, size: 54, color: Colors.white))),
            Text('Votre frigo se remplit tout seul :', style: Textes.corpsFort),
            Text('• dans Courses, touchez ce que vous achetez ou avez déjà ;', style: Textes.corps),
            Text('• ajoutez ici ce qui reste d’avant ;', style: Textes.corps),
            Text('• « C’est prêt » en cuisine retire ce que le plat a utilisé.', style: Textes.corps),
            Text('Votre semaine utilise d’abord ce qui doit être fini.', style: Textes.doux),
          ],
        ),
      );

  Widget _idee(IdeeFrigo i) => Bloc(
        key: Key('idee-${i.recette.id}'),
        padding: const EdgeInsets.all(12),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EcranRecette(recette: i.recette))),
        child: Row(
          spacing: 12,
          children: [
            Plat(recette: i.recette, teinte: Teinte.miel, taille: 64),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(i.recette.titre, style: Textes.corpsFort),
                  Text(
                    '${i.auFrigo} ingrédient${i.auFrigo > 1 ? 's' : ''} sur ${i.ingredients} à la maison'
                    '${i.sauveUnAliment ? ' · finit un aliment' : ''}',
                    style: Textes.aide,
                  ),
                ],
              ),
            ),
            const Icon(LucideIcons.chevronRight, color: Couleurs.doux),
          ],
        ),
      );
}

class _LigneFrigo extends StatelessWidget {
  const _LigneFrigo({required this.article, required this.derniere, this.cle});
  final ArticleFrigo article;
  final bool derniere;
  final String? cle;

  @override
  Widget build(BuildContext context) {
    final a = article, aujourdhui = maintenant();
    return InkWell(
      key: Key(cle ?? 'frigo-${a.ingredient.id}-${a.rangement.name}'),
      onTap: () => ouvrirArticleFrigo(context, a),
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(border: derniere ? null : const Border(bottom: BorderSide(color: Couleurs.trait))),
        child: Row(
          spacing: 12,
          children: [
            PhotoIngredient(a.ingredient, taille: 44),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.ingredient.nom, style: Textes.corps),
                  Text(libelleLimite(a, aujourdhui), style: Textes.texte(13.5, fort: true, couleur: couleurLimite(a, aujourdhui))),
                ],
              ),
            ),
            Text(formaterQuantite(a.quantite, a.unite), style: Textes.corpsFort),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Ajouter et modifier

/// L'unité la plus utilisée par les recettes pour cet ingrédient (g, ml, pièce, pot).
String uniteHabituelle(DepotDonnees depot, Ingredient i) {
  final n = <String, int>{};
  for (final r in depot.recettes) {
    for (final l in r.lignes) {
      if (l.ingredient == i) n[l.unite] = (n[l.unite] ?? 0) + 1;
    }
  }
  if (n.isEmpty) return i.grammesParPiece != null ? 'pièce' : 'g';
  return n.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
}

double _pas(String unite) => switch (unite) { 'pièce' || 'pot' => 1, _ => 50 };
double _quantiteDeDepart(String unite) => switch (unite) { 'pièce' => 6, 'pot' => 4, _ => 500 };

/// Choisir un aliment, puis sa quantité, sa place et sa date.
Future<void> ouvrirAjoutFrigo(BuildContext context) async {
  final depot = context.read<DepotDonnees>();
  final i = await showModalBottomSheet<Ingredient>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Couleurs.email,
    builder: (_) => _ChoixIngredient(ingredients: depot.ingredientsTries),
  );
  if (i == null || !context.mounted) return;
  final unite = uniteHabituelle(depot, i);
  await _ouvrirFiche(context, ingredient: i, unite: unite);
}

Future<void> ouvrirArticleFrigo(BuildContext context, ArticleFrigo a) =>
    _ouvrirFiche(context, ingredient: a.ingredient, unite: a.unite, article: a);

Future<void> _ouvrirFiche(BuildContext context, {required Ingredient ingredient, required String unite, ArticleFrigo? article}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Couleurs.email,
      builder: (_) => ChangeNotifierProvider.value(
        value: context.read<ServiceFrigo>(),
        child: _FicheAliment(ingredient: ingredient, unite: unite, article: article),
      ),
    );

class _ChoixIngredient extends StatefulWidget {
  const _ChoixIngredient({required this.ingredients});
  final List<Ingredient> ingredients;

  @override
  State<_ChoixIngredient> createState() => _ChoixIngredientState();
}

class _ChoixIngredientState extends State<_ChoixIngredient> {
  String _texte = '';

  @override
  Widget build(BuildContext context) {
    final cherche = sansAccents(_texte.trim());
    final l = [for (final i in widget.ingredients) if (cherche.isEmpty || sansAccents(i.nom).contains(cherche)) i].take(30).toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(Espaces.marge, 0, Espaces.marge, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Text('Quel aliment ?', style: Textes.titre(26)),
            TextField(
              key: const Key('chercher-aliment'),
              autofocus: true,
              onChanged: (t) => setState(() => _texte = t),
              style: Textes.texte(16),
              decoration: InputDecoration(
                hintText: 'Poulet, tomate, yaourt…',
                hintStyle: Textes.texte(16, couleur: Couleurs.doux),
                prefixIcon: const Icon(LucideIcons.search, size: 22, color: Couleurs.brun),
                filled: true,
                fillColor: Couleurs.blanc,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
              ),
            ),
            Expanded(
              child: l.isEmpty
                  ? Text('Aucun aliment de ce nom.', style: Textes.doux)
                  : ListView(
                      children: [
                        for (final i in l)
                          InkWell(
                            key: Key('aliment-${i.id}'),
                            onTap: () => Navigator.of(context).pop(i),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 56),
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                spacing: 12,
                                children: [
                                  PhotoIngredient(i, taille: 40),
                                  Expanded(child: Text(i.nom, style: Textes.corps)),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FicheAliment extends StatefulWidget {
  const _FicheAliment({required this.ingredient, required this.unite, this.article});
  final Ingredient ingredient;
  final String unite;
  final ArticleFrigo? article;

  @override
  State<_FicheAliment> createState() => _FicheAlimentState();
}

class _FicheAlimentState extends State<_FicheAliment> {
  late double _quantite = widget.article?.quantite ?? _quantiteDeDepart(widget.unite);
  late Rangement _rangement = widget.article?.rangement ?? Rangement.pour(widget.ingredient);
  late DateTime? _limite = widget.article == null
      ? Frigo.limitePour(widget.ingredient, _rangement, maintenant())
      : widget.article!.limite;

  ServiceFrigo get _service => context.read<ServiceFrigo>();

  void _changerRangement(Rangement r) => setState(() {
        _rangement = r;
        _limite = Frigo.limitePour(widget.ingredient, r, maintenant());
      });

  Future<void> _enregistrer() async {
    final a = widget.article;
    if (a == null) {
      await _service.ajouter(widget.ingredient, _quantite, widget.unite, rangement: _rangement, limite: _limite, limiteChoisie: true);
    } else {
      final rangementChange = _rangement != a.rangement;
      await _service.modifier(a, quantite: _quantite, rangement: rangementChange ? _rangement : null);
      await _service.modifier(a, limite: _limite, sansLimite: _limite == null);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _retirer({required bool jete}) async {
    await _service.retirer(widget.article!, jete: jete);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.article, pas = _pas(widget.unite), aujourdhui = maintenant();
    final presse = a != null && a.rangement == Rangement.frigo && (a.joursRestants(aujourdhui) ?? 99) <= 1 && Frigo.seCongele(a.ingredient);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(Espaces.marge, 0, Espaces.marge, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          Row(
            spacing: 12,
            children: [
              PhotoIngredient(widget.ingredient, taille: 52),
              Expanded(child: Text(widget.ingredient.nom, style: Textes.titre(26))),
            ],
          ),
          Bloc(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(formaterQuantite(_quantite, widget.unite), key: const Key('quantite-aliment'), style: Textes.titre(24)),
                ),
                BoutonRond(
                  key: const Key('quantite-moins'),
                  icone: LucideIcons.minus,
                  nom: 'Moins',
                  taille: 48,
                  onPressed: _quantite > pas ? () => setState(() => _quantite -= pas) : null,
                ),
                BoutonRond(
                  key: const Key('quantite-plus'),
                  icone: LucideIcons.plus,
                  nom: 'Plus',
                  taille: 48,
                  teinte: Teinte.miel,
                  onPressed: () => setState(() => _quantite += pas),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in Rangement.values)
                Puce(key: Key('rangement-${r.name}'), libelle: r.libelle, selectionnee: _rangement == r, onTap: () => _changerRangement(r)),
            ],
          ),
          Bloc(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('À consommer avant', style: Textes.aide),
                      Text(_limite == null ? 'Se garde' : '${formaterJour(_limite!)} ${mois[_limite!.month - 1]}',
                          key: const Key('limite-aliment'), style: Textes.corpsFort),
                    ],
                  ),
                ),
                BoutonRond(
                  key: const Key('limite-moins'),
                  icone: LucideIcons.minus,
                  nom: 'Un jour de moins',
                  taille: 48,
                  onPressed: _limite == null ? null : () => setState(() => _limite = _limite!.subtract(const Duration(days: 1))),
                ),
                BoutonRond(
                  key: const Key('limite-plus'),
                  icone: LucideIcons.plus,
                  nom: 'Un jour de plus',
                  taille: 48,
                  teinte: Teinte.miel,
                  onPressed: () => setState(() => _limite = (_limite ?? jourSeul(aujourdhui)).add(const Duration(days: 1))),
                ),
              ],
            ),
          ),
          if (presse)
            Info(
              ton: TonInfo.attention,
              action: Lien(key: const Key('congeler'), libelle: 'Le congeler', onPressed: () => _changerRangement(Rangement.congelateur)),
              child: const Text('Pas prévu à temps ? Congelé, il se garde des semaines.'),
            ),
          Bouton(key: const Key('enregistrer-aliment'), libelle: a == null ? 'Mettre dans le frigo' : 'Enregistrer', onPressed: _enregistrer),
          if (a != null)
            Row(
              children: [
                Expanded(child: Lien(key: const Key('aliment-fini'), libelle: 'C’est fini', onPressed: () => _retirer(jete: false))),
                Expanded(
                  child: Lien(key: const Key('aliment-jete'), libelle: 'Jeté', couleur: Couleurs.erreur, onPressed: () => _retirer(jete: true)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
