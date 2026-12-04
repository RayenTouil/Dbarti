// Lit le conditionnement dans le nom d'un produit : « Riz Long Grain 1Kg » → « 1 kg ».
// Le format rendu est celui que l'application sait lire (produit.dart, contenuDuConditionnement).

const nombre = (t: string) => Number(t.replace(',', '.'));

function arrondi(n: number): string {
  return String(Math.round(n * 1000) / 1000).replace('.', ',');
}

/** Masse ou volume total en g ou ml, ou nombre de pièces. */
export interface Contenu {
  quantite: number;
  unite: 'g' | 'ml' | 'pièce';
}

export function lireContenu(nom: string, venduAuPoids = false): Contenu | null {
  if (venduAuPoids) return { quantite: 1000, unite: 'g' };
  const t = nom.toLowerCase().replace(/ /g, ' ');
  // « 4x125g », « 4 x 125 g », « 6*1l »
  const lot = /(\d+)\s*[x×*]\s*(\d+(?:[.,]\d+)?)\s*(kg|gr?|cl|ml|l)\b/.exec(t);
  const simple = /(\d+(?:[.,]\d+)?)\s*(kg|gr?|cl|ml|l|litres?)\b/.exec(t);
  const m = lot ?? simple;
  if (m) {
    const fois = lot ? Number(lot[1]) : 1;
    const q = nombre(lot ? lot[2]! : m[1]!) * fois;
    const u = (lot ? lot[3] : m[2])!;
    if (u === 'kg') return { quantite: q * 1000, unite: 'g' };
    if (u === 'g' || u === 'gr') return { quantite: q, unite: 'g' };
    if (u === 'cl') return { quantite: q * 10, unite: 'ml' };
    if (u === 'ml') return { quantite: q, unite: 'ml' };
    return { quantite: q * 1000, unite: 'ml' }; // l, litre, litres
  }
  // « Œufs x6 », « Plateau 30 œufs », « 6 pièces »
  const pieces = /(?:x\s*(\d+)\b)|(\d+)\s*(?:pi[eè]ces?|pcs|unit[ée]s?|[œo]eufs?)\b|plateau\s*(?:de\s*)?(\d+)/.exec(t);
  if (pieces) return { quantite: Number(pieces[1] ?? pieces[2] ?? pieces[3]), unite: 'pièce' };
  return null;
}

/** Texte de conditionnement lu par l'application : « 500 g », « 1 kg », « 1,5 L », « 6 pièces ». */
export function texteConditionnement(c: Contenu): string {
  if (c.unite === 'g') return c.quantite >= 1000 ? `${arrondi(c.quantite / 1000)} kg` : `${arrondi(c.quantite)} g`;
  if (c.unite === 'ml') return c.quantite >= 1000 ? `${arrondi(c.quantite / 1000)} L` : `${arrondi(c.quantite)} ml`;
  return c.quantite > 1 ? `${c.quantite} pièces` : '1 pièce';
}
