// Écran 02 — Créer un compte, et son état d'erreur 02E.
// Trois champs seulement ; règle du mot de passe affichée avant la saisie ;
// consentement explicite aux données de santé (loi organique n° 2004-63), non coché par défaut.
// Le bouton reste actif : un appui montre toutes les erreurs en une fois.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../composants/boutons.dart';
import '../composants/ecran_glacure.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../services/service_authentification.dart';
import '../services/service_profil.dart';
import '../outils/validation.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';
import 'ecran_03_connexion.dart';
import 'ecran_questionnaire.dart';

class EcranInscription extends StatefulWidget {
  const EcranInscription({super.key});

  @override
  State<EcranInscription> createState() => _EcranInscriptionState();
}

class _EcranInscriptionState extends State<EcranInscription> {
  final _nom = TextEditingController();
  final _email = TextEditingController();
  final _motDePasse = TextEditingController();
  bool _consentement = false;
  bool _masque = true;
  bool _envoi = false;
  Map<String, String> _erreurs = {}; // écran 02E quand non vide

  @override
  void dispose() {
    _nom.dispose();
    _email.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  Future<void> _continuer() async {
    final erreurs = <String, String>{
      'nom': ?erreurNom(_nom.text),
      'email': ?erreurEmail(_email.text),
      'motDePasse': ?erreurMotDePasse(_motDePasse.text),
      if (!_consentement) 'consentement': 'Cochez la case pour que Dbarti puisse personnaliser vos repas.',
    };
    setState(() => _erreurs = erreurs);
    if (erreurs.isNotEmpty) return;
    setState(() => _envoi = true);
    final auth = context.read<ServiceAuthentification>();
    final profil = context.read<ServiceProfil>();
    final navigateur = Navigator.of(context);
    try {
      await auth.inscrire(_nom.text, _email.text, _motDePasse.text, _consentement);
      profil.demarrer();
      navigateur.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const EcranQuestionnaire()), (_) => false);
    } on ErreurAuthentification catch (e) {
      setState(() => _erreurs = {'email': e.message});
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  void _enSavoirPlus() => showModalBottomSheet<void>(
        context: context,
        builder: (_) => Padding(
          padding: const EdgeInsets.fromLTRB(Espaces.marge, 0, Espaces.marge, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Vos données de santé', style: Textes.titre(24)),
              const SizedBox(height: 10),
              Text(
                'Votre poids, votre objectif et vos allergies servent uniquement à calculer votre besoin en '
                'calories et à choisir des recettes sûres pour vous.\n\n'
                'Elles restent sur votre téléphone : Dbarti n’a pas de serveur. Vous pouvez les modifier ou '
                'les supprimer à tout moment dans l’onglet Profil (« Supprimer mon compte et mes données »).',
                style: Textes.corps,
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: AutofillGroup(
          child: EcranGlacure(
            teinte: Teinte.cobalt,
            titre: 'Créer un compte',
            retour: true,
            pied: [
              Bouton(
                key: const Key('bouton-continuer-inscription'),
                libelle: 'Créer mon compte',
                chargement: _envoi,
                onPressed: _continuer,
              ),
              Lien(
                libelle: 'J’ai déjà un compte',
                onPressed: () => Navigator.of(context)
                    .pushReplacement(MaterialPageRoute<void>(builder: (_) => const EcranConnexion())),
              ),
            ],
            children: [
              ChampSaisie(
                cleChamp: const Key('champ-nom'),
                libelle: 'Prénom et nom',
                controleur: _nom,
                erreur: _erreurs['nom'],
                clavier: TextInputType.name,
                remplissage: const [AutofillHints.name],
              ),
              ChampSaisie(
                cleChamp: const Key('champ-email'),
                libelle: 'Adresse e-mail',
                controleur: _email,
                indice: 'nom@exemple.tn',
                erreur: _erreurs['email'],
                clavier: TextInputType.emailAddress,
                remplissage: const [AutofillHints.email],
              ),
              ChampSaisie(
                cleChamp: const Key('champ-mot-de-passe'),
                libelle: 'Mot de passe',
                controleur: _motDePasse,
                motDePasse: _masque,
                erreur: _erreurs['motDePasse'],
                aide: '8 caractères minimum, dont un chiffre.',
                remplissage: const [AutofillHints.newPassword],
                fin: OeilMotDePasse(masque: _masque, onPressed: () => setState(() => _masque = !_masque)),
              ),
              _consentementBloc(),
            ],
          ),
        ),
      );

  Widget _consentementBloc() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            checked: _consentement,
            child: Bloc(
              key: const Key('case-consentement'),
              padding: const EdgeInsets.all(16),
              onTap: () => setState(() => _consentement = !_consentement),
              child: Row(
                spacing: 14,
                children: [
                  Pastille(cochee: _consentement),
                  Expanded(
                    child: Text(
                      'J’accepte que Dbarti utilise mon poids, mon objectif et mes allergies, '
                      'seulement pour préparer mes repas.',
                      style: Textes.texte(14.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_erreurs['consentement'] case final e?)
            Padding(padding: const EdgeInsets.only(top: 8), child: MessageErreur(e)),
          Lien(libelle: 'En savoir plus', onPressed: _enSavoirPlus),
        ],
      );
}
