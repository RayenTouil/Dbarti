// Fonctions Cloud de Dbarti (région europe-west8, comme la base Firestore).
// Déploiement : `npx -y firebase-tools@latest deploy --only functions` (formule Blaze nécessaire).
import Anthropic from '@anthropic-ai/sdk';
import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { defineSecret } from 'firebase-functions/params';
import { HttpsError, onCall } from 'firebase-functions/v2/https';

import type { Ingredient, Profil, Recette } from '../commun/types.js';
import { choisisseurClaude } from '../semaine/claude.js';
import { composerSemaine as composer, ErreurSemaine } from '../semaine/composer.js';

initializeApp();
const db = getFirestore();
const CLE_CLAUDE = defineSecret('ANTHROPIC_API_KEY');

/** Nombre de semaines qu'un compte peut demander à l'IA par jour (le coût reste prévisible). */
const QUOTA_JOUR = 10;

let cache: { lu: number; recettes: Recette[]; ingredients: Map<string, Ingredient> } | null = null;

async function referentiel() {
  if (cache && Date.now() - cache.lu < 10 * 60_000) return cache;
  const [r, i] = await Promise.all([db.collection('recettes').get(), db.collection('ingredients').get()]);
  cache = {
    lu: Date.now(),
    recettes: r.docs.map((d) => d.data() as Recette).filter((x) => Array.isArray(x.typesRepas)),
    ingredients: new Map(i.docs.map((d) => [d.id, d.data() as Ingredient])),
  };
  return cache;
}

async function compterAppel(uid: string): Promise<void> {
  const jour = new Date().toISOString().slice(0, 10);
  const ref = db.doc(`quotas/${uid}`);
  await db.runTransaction(async (t) => {
    const q = (await t.get(ref)).data() as { jour?: string; nombre?: number } | undefined;
    const nombre = q?.jour === jour ? (q.nombre ?? 0) : 0;
    if (nombre >= QUOTA_JOUR) throw new HttpsError('resource-exhausted', 'Vous avez déjà préparé 10 semaines aujourd’hui. Réessayez demain.');
    t.set(ref, { jour, nombre: nombre + 1 });
  });
}

/**
 * La semaine du compte connecté. Le profil est lu dans la base (jamais envoyé par le téléphone),
 * les recettes interdites sont retirées par le code, Claude choisit parmi les autres.
 */
export const composerSemaine = onCall(
  { region: 'europe-west8', secrets: [CLE_CLAUDE], timeoutSeconds: 120, memory: '512MiB', maxInstances: 5 },
  async (req) => {
    const uid = req.auth?.uid;
    if (!uid) throw new HttpsError('unauthenticated', 'Connectez-vous pour préparer votre semaine.');
    const profil = (await db.doc(`utilisateurs/${uid}`).get()).data()?.profil as Profil | undefined;
    if (!profil?.besoinKcal) throw new HttpsError('failed-precondition', 'Terminez d’abord le questionnaire du profil.');
    await compterAppel(uid);
    const { recettes, ingredients } = await referentiel();
    const variante = Number.isInteger(req.data?.variante) ? Math.min(Math.max(req.data.variante as number, 0), 1000) : 0;
    try {
      const claude = new Anthropic({ apiKey: CLE_CLAUDE.value(), maxRetries: 2, timeout: 60_000 });
      return await composer(profil, recettes, ingredients, choisisseurClaude(claude), variante);
    } catch (e) {
      if (e instanceof ErreurSemaine) throw new HttpsError('failed-precondition', e.message);
      throw new HttpsError('internal', 'La préparation a échoué. Réessayez.');
    }
  },
);

