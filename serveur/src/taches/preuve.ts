// La preuve que l'application et le backend se parlent (vidéo de démonstration). Lecture seule.
//   npm run preuve
// Sans compte : une lecture publique (200) et une lecture privée refusée par les règles (403).
// Avec un compte de démonstration (DBARTI_DEMO_EMAIL et DBARTI_DEMO_MDP) : on se connecte comme
// l'application, puis chaque geste fait sur le téléphone s'affiche ici dès que le document change.
import { readFileSync } from 'node:fs';
import { argv } from 'node:process';
import { fileURLToPath, pathToFileURL } from 'node:url';

type Valeur = Record<string, any>;
export type Document = { fields?: Record<string, Valeur> };

/** Une valeur de l'API REST de Firestore : `{ integerValue: "3" }` → 3. */
export function lireValeur(v: Valeur): unknown {
  if ('integerValue' in v) return Number(v.integerValue);
  if ('mapValue' in v) return Object.fromEntries(Object.entries((v.mapValue.fields ?? {}) as Record<string, Valeur>).map(([k, x]) => [k, lireValeur(x)]));
  if ('arrayValue' in v) return ((v.arrayValue.values ?? []) as Valeur[]).map(lireValeur);
  return 'nullValue' in v ? null : Object.values(v)[0];
}

/** « tomate » → « 1000 g » : ce qu'il y a dans un document frigo, additionné par ingrédient et par unité. */
export function contenuDuFrigo(d: Document): Map<string, number> {
  const contenu = new Map<string, number>();
  for (const a of (d.fields?.articles ? lireValeur(d.fields.articles) : []) as { ingredient: string; quantite: number; unite: string }[]) {
    const cle = `${a.ingredient} (${a.unite})`;
    contenu.set(cle, (contenu.get(cle) ?? 0) + a.quantite);
  }
  return contenu;
}

/** Ce qui a changé entre deux lectures : « + tomate (g) : 0 → 1000 ». */
export function differences(avant: Map<string, number>, apres: Map<string, number>): string[] {
  const lignes: string[] = [];
  for (const cle of new Set([...avant.keys(), ...apres.keys()])) {
    const a = Math.round((avant.get(cle) ?? 0) * 10) / 10, b = Math.round((apres.get(cle) ?? 0) * 10) / 10;
    if (a !== b) lignes.push(`${b > a ? '+' : '-'} ${cle} : ${a} → ${b}`);
  }
  return lignes;
}

async function principal(): Promise<void> {
  // L'identifiant du projet et la clé publique de l'application (elle est dans chaque APK : ce n'est pas un secret).
  const options = readFileSync(fileURLToPath(new URL('../../../mobile/lib/firebase_options.dart', import.meta.url)), 'utf8');
  const lire = (champ: string) => new RegExp(`${champ}: '([^']+)'`).exec(options)![1]!;
  const base = `https://firestore.googleapis.com/v1/projects/${lire('projectId')}/databases/(default)/documents`;

  const montrer = async (titre: string, chemin: string) => {
    const r = await fetch(base + chemin);
    console.log(`\n${titre}\n  GET ${chemin}\n  → ${r.status} ${r.ok ? 'autorisé' : 'refusé par les règles de sécurité'}`);
    return r;
  };
  const recettes = (await (await montrer('1. Lecture publique, sans compte', '/recettes?pageSize=1')).json()) as { documents?: Document[] };
  const titre = recettes.documents?.[0]?.fields?.titre;
  if (titre) console.log(`  première recette : « ${lireValeur(titre)} »`);
  await montrer('2. Lecture des comptes, sans compte', '/utilisateurs?pageSize=1');

  const { DBARTI_DEMO_EMAIL: email, DBARTI_DEMO_MDP: password } = process.env;
  if (!email || !password) {
    console.log('\nPour suivre le frigo en direct : DBARTI_DEMO_EMAIL et DBARTI_DEMO_MDP (compte de démonstration).');
    return;
  }
  const c = await fetch(`https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${lire('apiKey')}`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ email, password, returnSecureToken: true }),
  });
  if (!c.ok) throw new Error(`Connexion refusée (${c.status}). Vérifiez l'e-mail et le mot de passe du compte de démonstration.`);
  const { localId, idToken } = (await c.json()) as { localId: string; idToken: string };
  console.log('\n3. Connexion du compte de démonstration\n  POST accounts:signInWithPassword\n  → 200, jeton reçu');

  const chemin = `/utilisateurs/${localId}/donnees/frigo`;
  console.log('\n4. Le frigo en direct : cochez un article sur le téléphone (Ctrl + C pour arrêter)\n  GET /utilisateurs/{uid}/donnees/frigo');
  let avant: Map<string, number> | null = null;
  for (;;) {
    const r = await fetch(base + chemin, { headers: { authorization: `Bearer ${idToken}` } });
    if (r.ok || r.status === 404) {
      const apres = contenuDuFrigo(r.ok ? ((await r.json()) as Document) : {});
      if (!avant) console.log(`  → ${r.status}, ${apres.size} aliments`);
      else for (const l of differences(avant, apres)) console.log(`  ${new Date().toLocaleTimeString('fr-FR')}  ${l}`);
      avant = apres;
    } else {
      console.log(`  → ${r.status}`);
    }
    await new Promise((ok) => setTimeout(ok, 1500));
  }
}

if (argv[1] && import.meta.url === pathToFileURL(argv[1]).href) {
  principal().catch((e: Error) => {
    console.error(e.message);
    process.exitCode = 1;
  });
}
