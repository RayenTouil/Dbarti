import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'base_de_donnees.dart';

/// Données de chaque compte dans Cloud Firestore, sur tous ses téléphones :
/// `utilisateurs/{uid}` (compte et profil) et `utilisateurs/{uid}/donnees/{boite}`
/// (plannings, liste, achats, frigo). Les règles de sécurité ne laissent lire un compte qu'à lui-même.
/// Le frigo est aussi gardé sur le téléphone : il sert hors ligne et ne bloque jamais l'écran.
/// Les réglages et la copie des recettes restent sur le téléphone ([local]).
class BaseFirestore implements BaseDeDonnees {
  BaseFirestore(this._db, this._local);

  final FirebaseFirestore _db;
  final BaseDeDonnees _local;

  static const _parCompte = {BaseDeDonnees.plannings, BaseDeDonnees.listes, BaseDeDonnees.achats, BaseDeDonnees.frigo};
  static const _aussiSurLeTelephone = {BaseDeDonnees.frigo};

  DocumentReference<Map<String, dynamic>>? _document(String boite, String cle) {
    if (boite == BaseDeDonnees.utilisateurs) return _db.collection('utilisateurs').doc(cle);
    if (_parCompte.contains(boite)) return _db.collection('utilisateurs').doc(cle).collection('donnees').doc(boite);
    return null; // stocké sur le téléphone
  }

  @override
  Future<Map<String, dynamic>?> lire(String boite, String cle) async {
    final doc = _document(boite, cle);
    if (doc == null) return _local.lire(boite, cle);
    if (_aussiSurLeTelephone.contains(boite)) {
      try {
        final enLigne = (await doc.get()).data();
        if (enLigne != null) return enLigne;
      } on Object {
        // hors ligne : la copie du téléphone
      }
      return _local.lire(boite, cle);
    }
    return (await doc.get()).data();
  }

  /// Un compte ne lit que ses propres données : la liste complète n'existe que sur le téléphone.
  @override
  Future<List<Map<String, dynamic>>> lireTout(String boite) => _local.lireTout(boite);

  @override
  Future<void> enregistrer(String boite, String cle, Map<String, dynamic> valeur) async {
    final doc = _document(boite, cle);
    if (doc == null) return _local.enregistrer(boite, cle, valeur);
    if (_aussiSurLeTelephone.contains(boite)) {
      await _local.enregistrer(boite, cle, valeur);
      // Envoyé en arrière-plan : sans réseau, Firestore l'enverra plus tard.
      unawaited(doc.set(valeur).catchError((Object _) {}));
      return;
    }
    await doc.set(valeur);
  }

  @override
  Future<void> supprimer(String boite, String cle) async {
    final doc = _document(boite, cle);
    if (doc == null) return _local.supprimer(boite, cle);
    if (_aussiSurLeTelephone.contains(boite)) await _local.supprimer(boite, cle);
    await doc.delete();
  }

  @override
  Future<String?> reglage(String cle) => _local.reglage(cle);

  @override
  Future<void> definirReglage(String cle, String? valeur) => _local.definirReglage(cle, valeur);
}

/// Lit en ligne les documents d'une collection commune modifiés depuis une date.
/// Les dates (`majLe`) sont converties en texte ISO pour la copie locale.
LecteurFirestore lecteurFirestore(FirebaseFirestore db) => (collection, depuis) async {
      Query<Map<String, dynamic>> q = db.collection(collection);
      if (depuis != null) q = q.where('majLe', isGreaterThan: Timestamp.fromDate(depuis));
      final r = await q.get();
      return [for (final d in r.docs) _texte({...d.data(), 'id': d.data()['id'] ?? d.id})];
    };

typedef LecteurFirestore = Future<List<Map<String, dynamic>>> Function(String collection, DateTime? depuis);

Map<String, dynamic> _texte(Map<String, dynamic> m) => {
      for (final MapEntry(:key, :value) in m.entries) key: _valeur(value),
    };

Object? _valeur(Object? v) => switch (v) {
      final Timestamp t => t.toDate().toIso8601String(),
      final Map<String, dynamic> m => _texte(m),
      final List<dynamic> l => [for (final x in l) _valeur(x)],
      _ => v,
    };
