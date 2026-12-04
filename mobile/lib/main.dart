import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'demarrage.dart';
import 'donnees/base_de_donnees.dart';
import 'donnees/base_firestore.dart';
import 'donnees/source_donnees.dart';
import 'externes/identite_firebase.dart';
import 'firebase_options.dart';

/// Dbarti — recettes, planning des repas sur 7 jours et liste de courses chiffrée en dinars.
/// Comptes : Firebase Authentication. Données : Cloud Firestore (avec une copie sur le téléphone).
/// Agent IA : fonction `composerSemaine` du serveur ; sans réseau, l'agent local prend le relais.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final local = await BaseDeDonneesHive.ouvrir();
  final db = FirebaseFirestore.instance;
  final fonctions = FirebaseFunctions.instanceFor(region: regionFonctions);
  final dependances = await Dependances.creer(
    base: BaseFirestore(db, local),
    identite: IdentiteFirebase(),
    source: SourceSynchronisee(fichiers: SourceFichiers(), copie: local, enLigne: lecteurFirestore(db)),
    serveur: (nom, donnees) async {
      final r = await fonctions.httpsCallable(nom).call<Map<String, dynamic>>(donnees);
      return Map<String, dynamic>.from(r.data);
    },
    collecter: false, // les prix sont collectés chaque nuit par le serveur, plus sur le téléphone
  );
  runApp(AppDbarti(dependances: dependances));
}

/// Région des fonctions du serveur (la même que Firestore).
const regionFonctions = 'europe-west8';
