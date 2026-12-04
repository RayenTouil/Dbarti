// Écran 04 — Questionnaire 1/6 : Votre corps. Les calories changent pendant qu'on règle.
import 'package:flutter/material.dart';

import '../composants/curseur.dart';
import '../composants/formulaire.dart';
import '../modeles/enumerations.dart';
import '../modeles/profil_nutritionnel.dart';
import '../theme/couleurs.dart';
import '../theme/typographie.dart';
import 'ecran_questionnaire.dart';

class EtapeCorps extends StatefulWidget {
  const EtapeCorps({super.key, required this.profil, required this.erreurs, required this.estimation});
  final ProfilNutritionnel profil;
  final Map<String, String> erreurs;

  /// Besoin estimé, affiché dans l'en-tête.
  final ValueNotifier<int?> estimation;

  @override
  State<EtapeCorps> createState() => _EtapeCorpsState();
}

class _EtapeCorpsState extends EtatEtape<EtapeCorps> {
  late int _age = widget.profil.age ?? 30;
  late int _taille = widget.profil.tailleCm ?? 165;
  late int _poids = (widget.profil.poidsKg ?? 65).round();
  late Sexe? _sexe = widget.profil.sexe;
  late NiveauActivite? _activite = widget.profil.activite;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _estimer();
    });
  }

  /// Le poids enregistré garde sa décimale si on ne touche pas au curseur.
  double get _poidsKg {
    final ancien = widget.profil.poidsKg;
    return ancien != null && ancien.round() == _poids ? ancien : _poids.toDouble();
  }

  @override
  Map<String, dynamic> reponses() =>
      {'age': _age, 'sexe': _sexe, 'tailleCm': _taille, 'poidsKg': _poidsKg, 'activite': _activite};

  void _estimer() => widget.estimation.value = (ProfilNutritionnel()
        ..age = _age
        ..sexe = _sexe
        ..tailleCm = _taille
        ..poidsKg = _poidsKg
        ..activite = _activite
        ..objectif = widget.profil.objectif)
      .besoinEstime;

  void _changer(VoidCallback f) {
    setState(f);
    _estimer();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.erreurs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        Onglets<Sexe>(
          options: Sexe.values,
          valeur: _sexe,
          libelle: (s) => s.libelle,
          onChanged: (s) => _changer(() => _sexe = s),
        ),
        if (e['sexe'] != null) MessageErreur(e['sexe']!),
        Curseur(
          key: const Key('curseur-age'),
          libelle: 'Âge',
          valeur: _age,
          min: 16,
          max: 100,
          unite: 'ans',
          teinte: Teinte.miel,
          onChanged: (v) => _changer(() => _age = v),
        ),
        Curseur(
          key: const Key('curseur-taille'),
          libelle: 'Taille',
          valeur: _taille,
          min: 100,
          max: 250,
          unite: 'cm',
          onChanged: (v) => _changer(() => _taille = v),
        ),
        Curseur(
          key: const Key('curseur-poids'),
          libelle: 'Poids',
          valeur: _poids,
          min: 30,
          max: 250,
          unite: 'kg',
          teinte: Teinte.cobalt,
          onChanged: (v) => _changer(() => _poids = v),
        ),
        Text('Activité', style: Textes.corpsFort),
        for (final n in NiveauActivite.values)
          Option(
            key: Key('activite-${n.name}'),
            titre: n.libelle,
            detail: n.description,
            selectionnee: _activite == n,
            onTap: () => _changer(() => _activite = n),
            fin: Pastille(cochee: _activite == n),
          ),
        if (e['activite'] != null) MessageErreur(e['activite']!),
      ],
    );
  }
}
