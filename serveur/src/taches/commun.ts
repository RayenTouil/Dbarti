// Ce qui est commun aux tâches lancées à la main ou chaque nuit (GitHub Actions).
// Accès à Firestore : un compte de service Google (GOOGLE_APPLICATION_CREDENTIALS).
import { applicationDefault, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

import { StockageFirestore } from '../commun/stockage.js';
import type { Recette } from '../commun/types.js';

export const PROJET = process.env.DBARTI_PROJET ?? 'dbari-8eb19';

export function stockage(): StockageFirestore {
  initializeApp({ credential: applicationDefault(), projectId: PROJET });
  return new StockageFirestore(getFirestore());
}

/** Contact mis dans l'en-tête User-Agent des requêtes (demandé par Wikimedia). */
export function contact(): string {
  const c = process.env.DBARTI_CONTACT;
  if (!c) console.warn('DBARTI_CONTACT absent : mettez une adresse ou une page de contact du projet.');
  return c ?? 'projet étudiant Dbarti';
}

export function exiger(nom: string): void {
  if (!process.env[nom]) {
    console.error(`Variable ${nom} absente. Voir serveur/README.md.`);
    process.exit(1);
  }
}

export async function recettes(s: StockageFirestore): Promise<Recette[]> {
  return [...(await s.lire('recettes')).values()] as unknown as Recette[];
}

/** Valeur d'une option « --nom=valeur ». */
export function option(nom: string, defaut: number): number {
  const a = process.argv.find((x) => x.startsWith(`--${nom}=`));
  return a ? Number(a.split('=')[1]) : defaut;
}
