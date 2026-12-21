// Écran 17 — Faire ses courses (séquence 6) : livraison ou magasin. Dbarti ne prend aucun paiement.
// Si le téléphone ne peut pas ouvrir le lien, un message le dit et la liste reste dans Courses.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/ecran_glacure.dart';
import '../composants/formulaire.dart';
import '../composants/mouvement.dart';
import '../modeles/enseigne.dart';
import '../modeles/enumerations.dart';
import '../modeles/liste_courses.dart';
import '../outils/format.dart';
import '../services/service_authentification.dart';
import '../services/service_courses.dart';
import '../theme/couleurs.dart';
import '../theme/typographie.dart';

class EcranAchat extends StatefulWidget {
  const EcranAchat({super.key});

  @override
  State<EcranAchat> createState() => _EcranAchatState();
}

class _EcranAchatState extends State<EcranAchat> {
  late ModeAchat _mode = _enseigne?.livraisonDisponible ?? false ? ModeAchat.livraison : ModeAchat.magasin;
  bool _envoi = false;

  Enseigne? get _enseigne => context.read<ServiceAuthentification>().utilisateurCourant?.profil?.enseigne;

  Future<void> _continuer(ListeCourses liste) async {
    setState(() => _envoi = true);
    await context.read<ServiceCourses>().acheter(liste, _mode); // 4 : acheter(liste, mode)
    if (!mounted) return;
    setState(() => _envoi = false);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => EcranListePrete(mode: _mode, liste: liste, domaine: _enseigne!.domaine)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final liste = context.watch<ServiceCourses>().liste;
    final enseigne = _enseigne;
    if (liste == null || enseigne == null) return const Scaffold();
    return Scaffold(
      body: EcranGlacure(
        teinte: Teinte.cobalt,
        titre: 'Comment ?',
        retour: true,
        pied: [
          Bouton(
            key: const Key('bouton-continuer-achat'),
            libelle: _mode == ModeAchat.livraison ? 'Copier la liste' : 'Voir le chemin',
            chargement: _envoi,
            onPressed: () => _continuer(liste),
          ),
        ],
        children: [
          _option(
            mode: ModeAchat.livraison,
            titre: 'Livraison',
            detail: enseigne.livraisonDisponible
                ? 'Vous collez la liste sur ${enseigne.domaine} et vous payez là-bas.'
                : 'Pas de livraison chez ${enseigne.nom} pour le moment.',
            icone: LucideIcons.truck,
            teinte: Teinte.miel,
            possible: enseigne.livraisonDisponible,
          ),
          _option(
            mode: ModeAchat.magasin,
            titre: 'En magasin',
            detail: 'La liste par rayon et le chemin du magasin.',
            icone: LucideIcons.store,
            teinte: Teinte.cobalt,
          ),
          Center(child: Text('Dbarti ne prend aucun paiement.', textAlign: TextAlign.center, style: Textes.doux)),
        ],
      ),
    );
  }

  Widget _option({
    required ModeAchat mode,
    required String titre,
    required String detail,
    required IconData icone,
    required Teinte teinte,
    bool possible = true,
  }) =>
      Option(
        key: Key('option-${mode.name}'),
        titre: titre,
        detail: detail,
        selectionnee: _mode == mode,
        onTap: possible ? () => setState(() => _mode = mode) : null,
        debut: Assiette(teinte: teinte, taille: 92, child: Icon(icone, size: 38, color: teinte.texte)),
      );
}

/// La liste est copiée (livraison) ou prête (magasin) : on ouvre le site ou la carte.
class EcranListePrete extends StatelessWidget {
  const EcranListePrete({super.key, required this.mode, required this.liste, required this.domaine});
  final ModeAchat mode;
  final ListeCourses liste;
  final String domaine;

  Future<void> _ouvrir(BuildContext context) async {
    final messager = ScaffoldMessenger.of(context);
    final lien = context.read<ServiceCourses>().lien;
    var ouvert = false;
    try {
      ouvert = lien != null && await launchUrl(Uri.parse(lien), mode: LaunchMode.externalApplication);
    } catch (_) {
      // aucun navigateur ou aucune carte sur ce téléphone
    }
    if (!ouvert) {
      messager.showSnackBar(
        const SnackBar(content: Text('Ce téléphone ne peut pas ouvrir le lien. Votre liste reste dans Courses.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final livraison = mode == ModeAchat.livraison;
    return Scaffold(
      body: EcranGlacure(
        teinte: Teinte.vert,
        titre: livraison ? 'Liste copiée' : 'Liste prête',
        retour: true,
        pied: [
          Bouton(
            key: const Key('ouvrir-enseigne'),
            libelle: livraison ? 'Ouvrir $domaine' : 'Ouvrir la carte',
            onPressed: () => _ouvrir(context),
          ),
          Bouton(
            key: const Key('tout-ranger'),
            libelle: 'J’ai tout acheté',
            teinte: Teinte.blanc,
            onPressed: () async {
              final messager = ScaffoldMessenger.of(context);
              final navigateur = Navigator.of(context);
              final n = await context.read<ServiceCourses>().toutRanger();
              navigateur.popUntil((r) => r.isFirst);
              messager.showSnackBar(SnackBar(content: Text('$n article${n > 1 ? 's' : ''} rangé${n > 1 ? 's' : ''} dans votre frigo.')));
            },
          ),
          Lien(
            libelle: 'Retour aux courses',
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
          ),
        ],
        children: [
          const Center(
            child: Roule(
              child: Assiette(
                teinte: Teinte.miel,
                taille: 220,
                child: Icon(LucideIcons.check, size: 110, color: Couleurs.vertFonce),
              ),
            ),
          ),
          Center(
            child: Text(
              '${liste.nbArticlesComptes} articles, ${formaterDT(liste.totalDT)}',
              textAlign: TextAlign.center,
              style: Textes.texte(17, fort: true),
            ),
          ),
          if (livraison)
            Center(
              child: Text('Vous quittez Dbarti. Votre liste reste dans Courses.',
                  textAlign: TextAlign.center, style: Textes.doux),
            ),
        ],
      ),
    );
  }
}
