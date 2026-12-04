import 'package:firebase_auth/firebase_auth.dart';

import 'identite.dart';

/// Identité avec Firebase Authentication (e-mail et mot de passe).
class IdentiteFirebase implements Identite {
  IdentiteFirebase([FirebaseAuth? auth]) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  String? get uidCourant => _auth.currentUser?.uid;

  @override
  Future<String> creerCompte(String email, String motDePasse) async {
    try {
      final r = await _auth.createUserWithEmailAndPassword(email: email, password: motDePasse);
      return r.user!.uid;
    } on FirebaseAuthException catch (e) {
      throw ErreurIdentite(_message(e.code));
    }
  }

  @override
  Future<String?> connecter(String email, String motDePasse) async {
    try {
      final r = await _auth.signInWithEmailAndPassword(email: email, password: motDePasse);
      return r.user?.uid;
    } on FirebaseAuthException catch (e) {
      if (const {'invalid-credential', 'wrong-password', 'user-not-found', 'invalid-email'}.contains(e.code)) {
        return null;
      }
      throw ErreurIdentite(_message(e.code));
    }
  }

  @override
  Future<void> deconnecter() => _auth.signOut();

  @override
  Future<void> envoyerLienMotDePasse(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      // Une adresse sans compte ne doit pas se distinguer d'une adresse connue.
      if (e.code != 'user-not-found') throw ErreurIdentite(_message(e.code));
    }
  }

  @override
  Future<void> supprimerCompte() async {
    try {
      await _auth.currentUser?.delete();
    } on FirebaseAuthException catch (e) {
      throw ErreurIdentite(_message(e.code));
    }
  }

  static String _message(String code) => switch (code) {
        'email-already-in-use' => 'Un compte existe déjà avec cette adresse. Connectez-vous.',
        'weak-password' => 'Mot de passe trop faible : 8 caractères minimum, dont un chiffre.',
        'invalid-email' => 'Adresse e-mail invalide.',
        'network-request-failed' => 'Pas de connexion Internet. Réessayez.',
        'too-many-requests' => 'Trop d’essais. Attendez quelques minutes.',
        'requires-recent-login' => 'Pour supprimer le compte, déconnectez-vous puis reconnectez-vous, et recommencez.',
        _ => 'Le service des comptes ne répond pas. Réessayez.',
      };
}
