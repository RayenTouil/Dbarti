// « Mot de passe oublié » : un lien de nouveau mot de passe est envoyé par e-mail (Firebase).
// Le message est le même que l'adresse ait un compte ou non.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../composants/boutons.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../services/service_authentification.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';

Future<void> demanderNouveauMotDePasse(BuildContext context, String email) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ChangeNotifierProvider.value(
        value: context.read<ServiceAuthentification>(),
        child: _FeuilleMotDePasse(email: email),
      ),
    );

class _FeuilleMotDePasse extends StatefulWidget {
  const _FeuilleMotDePasse({required this.email});
  final String email;

  @override
  State<_FeuilleMotDePasse> createState() => _FeuilleMotDePasseState();
}

class _FeuilleMotDePasseState extends State<_FeuilleMotDePasse> {
  late final _email = TextEditingController(text: widget.email);
  String? _erreur;
  bool _envoye = false;
  bool _envoi = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    setState(() => _envoi = true);
    try {
      await context.read<ServiceAuthentification>().reinitialiserMotDePasse(_email.text);
      setState(() {
        _envoye = true;
        _erreur = null;
      });
    } on ErreurAuthentification catch (e) {
      setState(() => _erreur = e.message);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
          Espaces.marge,
          0,
          Espaces.marge,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Text('Nouveau mot de passe', style: Textes.titre(26)),
              if (_envoye)
                const Info(
                  key: Key('lien-envoye'),
                  child: Text('Si un compte existe avec cette adresse, un lien vient d’être envoyé. '
                      'Regardez aussi dans les courriers indésirables.'),
                )
              else ...[
                Text('Nous envoyons un lien pour choisir un nouveau mot de passe.', style: Textes.doux),
                ChampSaisie(
                  cleChamp: const Key('email-oubli'),
                  libelle: 'Adresse e-mail',
                  controleur: _email,
                  erreur: _erreur,
                  clavier: TextInputType.emailAddress,
                ),
              ],
              Bouton(
                key: const Key('envoyer-lien'),
                libelle: _envoye ? 'Fermer' : 'Envoyer le lien',
                chargement: _envoi,
                onPressed: _envoye ? () => Navigator.of(context).pop() : _envoyer,
              ),
            ],
          ),
        ),
      );
}
