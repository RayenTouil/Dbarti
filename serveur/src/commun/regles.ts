// Règles de sûreté et de calcul, recopiées de l'application (ServicePlanning, Recette).
// L'IA propose ; ces règles décident. Elles ne dépendent d'aucun service externe.
import type { Allergene, Categorie, Ingredient, Ligne, Profil, Recette, Regime } from './types.js';

export type Ingredients = ReadonlyMap<string, Ingredient>;

/** Pourquoi la recette est refusée pour ce profil ; null si elle est sûre. */
export function raisonDuRefus(r: Recette, p: Profil, ingredients: Ingredients): string | null {
  const lus = r.lignes.map((l) => ingredients.get(l.ingredient));
  if (lus.some((i) => i === undefined)) return 'Ingrédient inconnu';
  if (p.allergies.length > 0 && (r.statut === 'a_verifier' || lus.some((i) => i!.aVerifier))) {
    return 'Allergènes pas encore vérifiés';
  }
  for (const i of lus) {
    const a = (i!.allergenes ?? []).find((x) => p.allergies.includes(x));
    if (a) return `Allergie : ${a}`;
  }
  const exclu = lus.find((i) => p.exclus.includes(i!.id));
  if (exclu) return `Aliment exclu : ${exclu!.nom.toLowerCase()}`;
  if (p.regime !== 'aucun' && !r.regimesCompatibles.includes(p.regime)) return `Régime ${p.regime}`;
  const manquants = r.equipements.filter((e) => !p.equipements.includes(e));
  const sansMethode = manquants.filter((e) => !r.methodes?.[e]);
  return sansMethode.length > 0 ? `Il faut : ${sansMethode.join(', ')}` : null;
}

const ANIMAL: ReadonlySet<Categorie> = new Set(['viande', 'poisson', 'fruitsDeMer', 'oeuf', 'laitier', 'miel']);
const CHAIR: ReadonlySet<Categorie> = new Set(['viande', 'poisson', 'fruitsDeMer']);

/** Régimes calculés depuis les ingrédients (jamais donnés par l'IA). */
export function regimesCompatibles(lignes: Ligne[], ingredients: Ingredients): Regime[] {
  const lus = lignes.map((l) => ingredients.get(l.ingredient));
  if (lus.some((i) => i === undefined || i.categorie === undefined)) return [];
  const cats = lus.map((i) => i!.categorie!);
  const regimes: Regime[] = [];
  if (!cats.some((c) => CHAIR.has(c))) regimes.push('vegetarien');
  if (!cats.some((c) => ANIMAL.has(c))) regimes.push('vegane');
  if (!lus.some((i) => (i!.allergenes ?? []).includes('gluten'))) regimes.push('sansGluten');
  return regimes;
}

/** Calories par portion, calculées depuis les ingrédients (g, ml, pièce, pot de 125 g). */
export function kcalParPortion(lignes: Ligne[], portions: number, ingredients: Ingredients): number | null {
  let total = 0;
  for (const l of lignes) {
    const i = ingredients.get(l.ingredient);
    if (!i) return null;
    const grammes =
      l.unite === 'g' || l.unite === 'ml' ? l.quantite
      : l.unite === 'pot' ? l.quantite * 125
      : i.grammesParPiece ? l.quantite * i.grammesParPiece
      : null;
    if (grammes === null) return null;
    total += (grammes * i.kcalPour100g) / 100;
  }
  return Math.round(total / Math.max(1, portions) / 10) * 10;
}

/** Mots qui signalent un allergène dans un nom d'ingrédient. Toujours ajoutés à ceux proposés par l'IA. */
const MOTS: Record<Allergene, RegExp> = {
  arachides: /arachide|cacahu[eè]te|peanut/i,
  gluten: /bl[ée]\b|farine|semoule|p[âa]tes?\b|pain|couscous|orge|seigle|avoine|boulgour|nouille|vermicelle|chapelure|biscuit|brick|malsouka|tortilla|spaghetti|penne|macaroni|lasagne|wheat|flour|bread|pasta/i,
  lactose: /lait|cr[èe]me|beurre|fromage|yaourt|yogourt|ricotta|mozzarella|parmesan|feta|ghee|lben|raïb|milk|cheese|butter|cream/i,
  fruitsDeMer: /crevette|calamar|seiche|poulpe|moules?|hu[iî]tre|crabe|homard|langoust|palourde|shrimp|squid|mussel/i,
  poisson: /poisson|thon|sardine|dorade|loup|merlu|saumon|maquereau|anchois|cabillaud|morue|tuna|salmon|fish/i,
  oeufs: /\b[œo]eufs?\b|\begg/i,
  fruitsACoque: /amande|noisette|noix|pistache|cajou|p[ée]can|macadamia|almond|walnut|hazelnut|pine nut|pignon/i,
  soja: /soja|soy|tofu|edamame|miso|tamari/i,
  sesame: /s[ée]same|tahin|halwa|sesame/i,
};

export function allergenesDuNom(nom: string): Allergene[] {
  return (Object.keys(MOTS) as Allergene[]).filter((a) => MOTS[a].test(nom));
}

/** « Pois chiches cuits » → « pois-chiches-cuits » (identifiants des documents). */
export function identifiant(texte: string): string {
  return texte
    .replace(/[œŒ]/g, 'oe')
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-|-$/g, '')
    .slice(0, 60);
}
