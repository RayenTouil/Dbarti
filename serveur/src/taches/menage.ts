// npm run menage : nutriments, pays d'origine, doublons et catégories (tâche de chaque nuit).
import { readFileSync } from 'node:fs';

import { lireNutriments } from '../commun/nutriments.js';
import { configIA, demandeur } from '../ia/modele.js';
import { completerNutriments, completerPays } from '../recettes/completer.js';
import { faireLeMenage, lireRetirees } from '../recettes/menage.js';
import { exiger, stockage } from './commun.js';

exiger('GOOGLE_APPLICATION_CREDENTIALS');
const monde = new URL('../../donnees/monde/', import.meta.url);
const lire = (nom: string) => readFileSync(new URL(nom, monde), 'utf8');
const s = stockage();
const config = configIA();
const ia = config && demandeur(config);

const n = await completerNutriments(s, lireNutriments(lire('nutriments.txt')), ia);
console.log(`Nutriments : ${n.ecrits} ingrédient(s) mis à jour${n.manquants.length ? `, sans valeur : ${n.manquants.join(', ')}` : ''}.`);
if (ia) console.log(`Pays : ${await completerPays(s, ia)} recette(s) complétée(s).`);
console.log(`Ménage : ${await faireLeMenage(s, lireRetirees(lire('retirees.txt')))} recette(s) modifiée(s).`);
