import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_ai/firebase_ai.dart';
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
/// Tout est gratuit : Firebase formule Spark (comptes, Firestore) et Gemini par Firebase AI Logic
/// (offre gratuite). Sans réseau, la copie locale et l'agent local prennent le relais.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final local = await BaseDeDonneesHive.ouvrir();
  final db = FirebaseFirestore.instance;
  final identite = IdentiteFirebase();
  Future<Dependances> charger() => Dependances.creer(
    base: BaseFirestore(db, local),
    identite: identite,
    source: SourceSynchronisee(fichiers: SourceFichiers(), copie: local, enLigne: lecteurFirestore(db)),
    ia: demanderGemini,
    collecter: false, // les prix sont collectés chaque nuit par le serveur, plus sur le téléphone
  );
  runApp(RacineDbarti(initiales: await charger(), charger: charger));
}

/// Modèle Gemini de l'offre gratuite (liste : firebase.google.com/docs/ai-logic/models).
const modeleGemini = 'gemini-3.5-flash-lite';

Future<String?> demanderGemini(String consigne, Map<String, Object?> schema) async {
  final modele = FirebaseAI.googleAI().generativeModel(
    model: modeleGemini,
    generationConfig: GenerationConfig(responseMimeType: 'application/json', responseJsonSchema: schema),
  );
  final r = await modele.generateContent([Content.text(consigne)]);
  return r.text;
}
