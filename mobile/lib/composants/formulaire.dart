import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';

/// Champ de saisie creusé dans l'émail. En erreur : bordure, icône et texte, jamais la couleur seule.
class ChampSaisie extends StatelessWidget {
  const ChampSaisie({
    super.key,
    required this.libelle,
    required this.controleur,
    this.aide,
    this.erreur,
    this.indice,
    this.motDePasse = false,
    this.clavier,
    this.cleChamp,
    this.remplissage,
    this.fin,
  });

  final String libelle;
  final TextEditingController controleur;
  final String? aide;
  final String? erreur;
  final String? indice;
  final bool motDePasse;
  final TextInputType? clavier;
  final Key? cleChamp;
  final Iterable<String>? remplissage;
  final Widget? fin;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder bord(Color c) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide(color: c, width: 2));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(libelle, style: Textes.texte(14.5, fort: true)),
        TextField(
          key: cleChamp,
          controller: controleur,
          obscureText: motDePasse,
          keyboardType: clavier,
          autofillHints: remplissage,
          style: Textes.texte(16.5),
          decoration: InputDecoration(
            filled: true,
            fillColor: erreur != null ? Couleurs.erreurClair : Couleurs.blanc,
            hintText: indice,
            hintStyle: Textes.texte(16, couleur: Couleurs.doux),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
            suffixIcon: fin,
            enabledBorder: bord(erreur != null ? Couleurs.erreur : Couleurs.creux),
            focusedBorder: bord(erreur != null ? Couleurs.erreur : Couleurs.vert),
          ),
        ),
        if (erreur != null) MessageErreur(erreur!),
        if (aide != null && erreur == null) Text(aide!, style: Textes.aide),
      ],
    );
  }
}

/// Afficher ou masquer le mot de passe.
class OeilMotDePasse extends StatelessWidget {
  const OeilMotDePasse({super.key, required this.masque, required this.onPressed});
  final bool masque;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: masque ? 'Afficher le mot de passe' : 'Masquer le mot de passe',
        onPressed: onPressed,
        icon: Icon(masque ? LucideIcons.eye : LucideIcons.eyeOff, size: 20, color: Couleurs.doux),
      );
}

/// Message sous un champ : icône + texte qui dit comment corriger.
class MessageErreur extends StatelessWidget {
  const MessageErreur(this.texte, {super.key});
  final String texte;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(LucideIcons.circleAlert, size: 16, color: Couleurs.erreur),
            ),
            Expanded(child: Text(texte, style: Textes.texte(14, fort: true, couleur: Couleurs.erreur))),
          ],
        ),
      );
}

/// Choix unique en deux ou trois parts (Femme / Homme, Ingrédients / Étapes).
class Onglets<T> extends StatelessWidget {
  const Onglets({super.key, required this.options, required this.valeur, required this.onChanged, required this.libelle});
  final List<T> options;
  final T? valeur;
  final ValueChanged<T> onChanged;
  final String Function(T) libelle;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(color: Couleurs.creux, borderRadius: BorderRadius.circular(30)),
        child: Row(
          children: [
            for (final o in options)
              Expanded(
                child: Semantics(
                  selected: o == valeur,
                  button: true,
                  child: Material(
                    color: o == valeur ? Couleurs.blanc : Colors.transparent,
                    borderRadius: BorderRadius.circular(25),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(25),
                      onTap: () => onChanged(o),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: Espaces.ciblePouce),
                        child: Center(child: Text(libelle(o), textAlign: TextAlign.center, style: Textes.corpsFort)),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// Puce : un appui suffit. Vert = choisi ; piment = interdit.
class Puce extends StatelessWidget {
  const Puce({super.key, required this.libelle, required this.selectionnee, required this.onTap, this.teinte = Teinte.vert});
  final String libelle;
  final bool selectionnee;
  final VoidCallback onTap;
  final Teinte teinte;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selectionnee,
        button: true,
        child: Material(
          color: selectionnee ? teinte.couleur : Couleurs.blanc,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Espaces.ciblePouce),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    if (selectionnee) Icon(LucideIcons.check, size: 16, color: teinte.texte),
                    Flexible(
                      child: Text(libelle,
                          style: Textes.texte(15, fort: true, couleur: selectionnee ? teinte.texte : Couleurs.brun)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// Grande option arrondie : une image ou une icône à gauche, un titre, une phrase.
class Option extends StatelessWidget {
  const Option({super.key, required this.titre, required this.selectionnee, required this.onTap, this.detail, this.debut, this.fin});
  final String titre;
  final String? detail;
  final bool selectionnee;
  final VoidCallback? onTap;
  final Widget? debut;
  final Widget? fin;

  @override
  Widget build(BuildContext context) {
    final texte = selectionnee ? Colors.white : Couleurs.brun;
    return Semantics(
      selected: selectionnee,
      button: true,
      child: Material(
        color: selectionnee ? Couleurs.vert : Couleurs.blanc,
        borderRadius: BorderRadius.circular(44),
        child: InkWell(
          borderRadius: BorderRadius.circular(44),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 76),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 18, 9),
              child: Row(
                spacing: 14,
                children: [
                  if (debut != null) debut! else const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(titre, style: Textes.texte(16.5, fort: true, couleur: texte, hauteur: 1.2)),
                        if (detail != null)
                          Text(detail!, style: Textes.texte(14.5, couleur: selectionnee ? const Color(0xFFD9F0E2) : Couleurs.doux)),
                      ],
                    ),
                  ),
                  ?fin,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pastille de choix : verte avec une coche, ou creusée.
class Pastille extends StatelessWidget {
  const Pastille({super.key, required this.cochee});
  final bool cochee;

  @override
  Widget build(BuildContext context) => Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: cochee ? Couleurs.vert : Couleurs.trait,
          shape: BoxShape.circle,
          border: Border.all(color: cochee ? Couleurs.vert : Couleurs.traitFort, width: 2),
        ),
        child: cochee ? const Icon(LucideIcons.check, size: 17, color: Colors.white) : null,
      );
}
