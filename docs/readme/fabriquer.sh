#!/usr/bin/env bash
# Assemble les images du README (ImageMagick 7). Les images viennent de Flutter :
#   cd mobile
#   flutter test --dart-define=README=true --update-goldens test/readme_test.dart
#   flutter test --dart-define=CAPTURES=true --update-goldens test/captures_test.dart
set -euo pipefail
cd "$(dirname "$0")"
C=../captures

# Bannière : l'émail coule, le logo roule, les plats se posent (70 ms par image, la dernière reste).
magick -delay 7 images/banniere_*.png -delay 400 images/banniere_15.png -resize 960x -layers optimize -loop 0 banniere.gif

# Les six pages de l'introduction, côte à côte.
magick $C/00_intro_{1,2,3,4,5,6}.png -resize 300x -background '#F1F6F0' -splice 16x0 +append -gravity east -splice 16x0 intro.png

# Démonstration : les écrans dans l'ordre d'une semaine.
magick -delay 170 $C/00_intro_1.png $C/01_bienvenue.png $C/12g_generation.png $C/12_aujourdhui.png \
  $C/12s_semaine.png $C/14_recette.png $C/15_cuisine.png $C/16_courses.png $C/20_frigo.png \
  -resize 300x -layers optimize -loop 0 demo.gif
