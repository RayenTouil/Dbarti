import 'package:flutter/material.dart';

import '../composants/elements.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';

/// Rubrique « À propos » : données de démonstration et crédits.
void afficherAPropos(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (_, defilement) => ListView(
          controller: defilement,
          padding: const EdgeInsets.fromLTRB(Espaces.marge, 0, Espaces.marge, 28),
          children: [
            Text('À propos de Dbarti', style: Textes.titre(25)),
            const SizedBox(height: 12),
            const Info(
              key: Key('mention-demonstration'),
              ton: TonInfo.attention,
              child: Text('Données de démonstration : les plats, les produits et les prix sont inventés. '
                  'Ils ne correspondent pas aux vrais catalogues des magasins.'),
            ),
            const SizedBox(height: 14),
            Text(
              'Votre compte, votre profil et vos listes restent sur ce téléphone. '
              'Les calories sont calculées avec la formule de Mifflin-St Jeor. Dbarti ne remplace pas un avis médical.',
              style: Textes.corps,
            ),
            const SizedBox(height: 16),
            Text('Crédits', style: Textes.titre(20)),
            const SizedBox(height: 6),
            Text(
              'Photos des plats : Wikimedia Commons (CC0, CC BY et CC BY-SA), recadrées, détourées ou éclaircies. '
              'Auteurs et liens dans le fichier CREDITS.md du code source.\n'
              'Polices : Bagel Fat One et Rubik, licence SIL Open Font.\n'
              'Icônes : Lucide, licence ISC.',
              style: Textes.aide,
            ),
          ],
        ),
      ),
    );
