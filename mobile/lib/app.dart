import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'demarrage.dart';
import 'ecrans/coquille_onglets.dart';
import 'ecrans/ecran_00_intro.dart';
import 'ecrans/ecran_01_bienvenue.dart';
import 'ecrans/ecran_questionnaire.dart';
import 'outils/horloge.dart';
import 'theme/theme.dart';

/// Garde l'application à jour toute seule : quand on la rouvre après [delai] en arrière-plan,
/// les recettes et les prix de la nuit sont relus, sans réinstaller ni fermer l'application.
class RacineDbarti extends StatefulWidget {
  const RacineDbarti({super.key, required this.initiales, required this.charger, this.delai = const Duration(hours: 3)});
  final Dependances initiales;
  final Future<Dependances> Function() charger;
  final Duration delai;

  @override
  State<RacineDbarti> createState() => _RacineDbartiState();
}

class _RacineDbartiState extends State<RacineDbarti> with WidgetsBindingObserver {
  late Dependances _dependances = widget.initiales;
  DateTime? _quittee;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _quittee = maintenant();
    if (state != AppLifecycleState.resumed) return;
    final quittee = _quittee;
    _quittee = null;
    if (quittee != null && maintenant().difference(quittee) >= widget.delai) unawaited(_actualiser());
  }

  Future<void> _actualiser() async {
    // Un profil en cours de saisie n'est pas interrompu.
    if (!(_dependances.auth.utilisateurCourant?.profil?.estComplet() ?? false)) return;
    try {
      final nouvelles = await widget.charger();
      if (mounted) setState(() => _dependances = nouvelles);
    } on Object {
      // Pas d'Internet : on garde ce qui est affiché.
    }
  }

  @override
  Widget build(BuildContext context) => AppDbarti(key: ObjectKey(_dependances), dependances: _dependances);
}

/// L'application : les écrans n'accèdent qu'aux 5 contrôleurs (et aux données de référence).
class AppDbarti extends StatelessWidget {
  const AppDbarti({super.key, required this.dependances});
  final Dependances dependances;

  @override
  Widget build(BuildContext context) {
    final d = dependances;
    return MultiProvider(
      providers: [
        Provider.value(value: d.depot),
        ChangeNotifierProvider.value(value: d.auth),
        ChangeNotifierProvider.value(value: d.profil),
        ChangeNotifierProvider.value(value: d.planning),
        ChangeNotifierProvider.value(value: d.courses),
        ChangeNotifierProvider.value(value: d.frigo),
      ],
      child: MaterialApp(
        title: 'Dbarti',
        debugShowCheckedModeBanner: false,
        theme: themeDbarti(),
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: _ecranDeDepart(d),
      ),
    );
  }

  /// Au lancement : l'introduction (00) la première fois, puis bienvenue (01), questionnaire (04)
  /// si le profil est incomplet, sinon le planning (12).
  static Widget _ecranDeDepart(Dependances d) {
    final u = d.auth.utilisateurCourant;
    if (u == null && !d.introVue) return EcranIntro(fini: d.marquerIntroVue);
    if (u == null) return const EcranBienvenue();
    if (!(u.profil?.estComplet() ?? false)) {
      d.profil.demarrer();
      return const EcranQuestionnaire();
    }
    return const CoquilleOnglets();
  }
}
