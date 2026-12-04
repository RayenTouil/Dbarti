// Écran 03 — Se connecter (séquence 1).
// verifierFormat() sur le téléphone avant tout envoi ; si les identifiants sont corrects :
// planning (profil complet) ou questionnaire (écran 04) ; sinon « E-mail ou mot de passe incorrect ».
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/ecran_glacure.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/mouvement.dart';
import '../donnees/depot_donnees.dart';
import '../outils/validation.dart';
import '../services/service_authentification.dart';
import '../services/service_courses.dart';
import '../services/service_planning.dart';
import '../services/service_profil.dart';
import '../theme/couleurs.dart';
import 'feuille_mot_de_passe.dart';
import 'coquille_onglets.dart';
import 'ecran_02_inscription.dart';
import 'ecran_questionnaire.dart';

class EcranConnexion extends StatefulWidget {
  const EcranConnexion({super.key});

  @override
  State<EcranConnexion> createState() => _EcranConnexionState();
}

class _EcranConnexionState extends State<EcranConnexion> {
  final _email = TextEditingController();
  final _motDePasse = TextEditingController();
  bool _masque = true;
  bool _envoi = false;
  String? _erreurEmail;
  String? _erreurMotDePasse;
  String? _erreurIdentifiants;

  @override
  void dispose() {
    _email.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  /// Message 3 : verifierFormat() — sans rien envoyer.
  bool verifierFormat() {
    setState(() {
      _erreurEmail = erreurEmail(_email.text);
      _erreurMotDePasse = _motDePasse.text.isEmpty ? 'Saisissez votre mot de passe.' : null;
      _erreurIdentifiants = null;
    });
    return _erreurEmail == null && _erreurMotDePasse == null;
  }

  Future<void> _seConnecter() async {
    if (!verifierFormat()) return; // 4 : message sous le champ
    setState(() => _envoi = true);
    final auth = context.read<ServiceAuthentification>();
    final profil = context.read<ServiceProfil>();
    final courses = context.read<ServiceCourses>();
    final planning = context.read<ServicePlanning>();
    final navigateur = Navigator.of(context);
    final u = await auth.connecter(_email.text, _motDePasse.text); // 5 : connecter(email, motDePasse)
    if (!mounted) return;
    setState(() => _envoi = false);
    if (u == null) {
      setState(() => _erreurIdentifiants = 'E-mail ou mot de passe incorrect'); // 13-14
      return;
    }
    if (u.profil?.estComplet() ?? false) {
      final p = u.planningCourant;
      if (p != null) await courses.restaurer(p);
      await planning.reverifier();
      navigateur.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const CoquilleOnglets()), (_) => false); // 11
    } else {
      profil.demarrer();
      navigateur.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const EcranQuestionnaire()), (_) => false); // 12
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: AutofillGroup(
          child: EcranGlacure(
            teinte: Teinte.cobalt,
            titre: 'Ravis de vous revoir',
            retour: true,
            pied: [
              Bouton(
                key: const Key('bouton-se-connecter'),
                libelle: 'Se connecter',
                chargement: _envoi,
                onPressed: _seConnecter,
              ),
              Lien(
                libelle: 'Créer un compte',
                onPressed: () => Navigator.of(context)
                    .pushReplacement(MaterialPageRoute<void>(builder: (_) => const EcranInscription())),
              ),
            ],
            children: [
              Center(
                child: Roule(
                  child: Plat(recette: context.read<DepotDonnees>().recette('r-lentilles'), teinte: Teinte.miel, taille: 160),
                ),
              ),
              ChampSaisie(
                cleChamp: const Key('connexion-email'),
                libelle: 'Adresse e-mail',
                controleur: _email,
                erreur: _erreurEmail,
                clavier: TextInputType.emailAddress,
                remplissage: const [AutofillHints.email],
              ),
              ChampSaisie(
                cleChamp: const Key('connexion-mot-de-passe'),
                libelle: 'Mot de passe',
                controleur: _motDePasse,
                motDePasse: _masque,
                erreur: _erreurMotDePasse,
                remplissage: const [AutofillHints.password],
                fin: OeilMotDePasse(masque: _masque, onPressed: () => setState(() => _masque = !_masque)),
              ),
              if (_erreurIdentifiants != null) Info(ton: TonInfo.erreur, child: Text(_erreurIdentifiants!)),
              Align(
                alignment: Alignment.centerRight,
                child: Lien(
                  key: const Key('mot-de-passe-oublie'),
                  libelle: 'Mot de passe oublié ?',
                  onPressed: () => demanderNouveauMotDePasse(context, _email.text),
                ),
              ),
            ],
          ),
        ),
      );
}
