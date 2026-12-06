// Accès aux documents : Firestore (Admin SDK) dans les tâches et les fonctions, mémoire dans les tests.
// Chaque écriture date le document (`majLe`) : l'application ne relit que les nouveautés.
import { FieldValue, type Firestore } from 'firebase-admin/firestore';

export type Doc = Record<string, unknown>;

export interface Stockage {
  /** Tous les documents d'une collection, par identifiant. */
  lire(collection: string): Promise<Map<string, Doc>>;
  /** Un document par son chemin (« utilisateurs/abc »), ou null. */
  document(chemin: string): Promise<Doc | null>;
  /** Écrit des documents (fusion avec l'existant) et met `majLe` à l'heure du serveur. */
  ecrire(collection: string, docs: ReadonlyArray<readonly [string, Doc]>): Promise<void>;
  definir(chemin: string, doc: Doc): Promise<void>;
}

export class StockageFirestore implements Stockage {
  constructor(private readonly db: Firestore) {}

  async lire(collection: string): Promise<Map<string, Doc>> {
    const r = await this.db.collection(collection).get();
    return new Map(r.docs.map((d) => [d.id, d.data()]));
  }

  async document(chemin: string): Promise<Doc | null> {
    return (await this.db.doc(chemin).get()).data() ?? null;
  }

  async ecrire(collection: string, docs: ReadonlyArray<readonly [string, Doc]>): Promise<void> {
    for (let i = 0; i < docs.length; i += 400) {
      const lot = this.db.batch();
      for (const [id, doc] of docs.slice(i, i + 400)) {
        lot.set(this.db.collection(collection).doc(id), { ...doc, majLe: FieldValue.serverTimestamp() }, { merge: true });
      }
      await lot.commit();
    }
  }

  async definir(chemin: string, doc: Doc): Promise<void> {
    await this.db.doc(chemin).set({ ...doc, majLe: FieldValue.serverTimestamp() }, { merge: true });
  }
}

/**
 * Refuse ce que Firestore refuserait, pour que les tests l'attrapent avant la collecte de la nuit :
 * un nom de champ vide, ou une valeur `undefined`.
 */
export function verifierPourFirestore(valeur: unknown, chemin: string): void {
  if (valeur === undefined) throw new Error(`Valeur undefined refusée par Firestore : ${chemin}`);
  if (valeur === null || typeof valeur !== 'object' || valeur instanceof Date) return;
  if (Array.isArray(valeur)) {
    valeur.forEach((v, i) => verifierPourFirestore(v, `${chemin}[${i}]`));
    return;
  }
  for (const [k, v] of Object.entries(valeur)) {
    if (k === '') throw new Error(`Nom de champ vide refusé par Firestore : ${chemin}`);
    verifierPourFirestore(v, `${chemin}.${k}`);
  }
}

export class StockageMemoire implements Stockage {
  readonly collections = new Map<string, Map<string, Doc>>();
  ecritures = 0;

  private c(nom: string): Map<string, Doc> {
    let c = this.collections.get(nom);
    if (!c) this.collections.set(nom, (c = new Map()));
    return c;
  }

  async lire(collection: string): Promise<Map<string, Doc>> {
    return new Map(this.c(collection));
  }

  async document(chemin: string): Promise<Doc | null> {
    const i = chemin.lastIndexOf('/');
    return this.c(chemin.slice(0, i)).get(chemin.slice(i + 1)) ?? null;
  }

  async ecrire(collection: string, docs: ReadonlyArray<readonly [string, Doc]>): Promise<void> {
    const c = this.c(collection);
    for (const [id, doc] of docs) {
      verifierPourFirestore(doc, `${collection}/${id}`);
      c.set(id, { ...c.get(id), ...doc, majLe: new Date() });
      this.ecritures++;
    }
  }

  async definir(chemin: string, doc: Doc): Promise<void> {
    const i = chemin.lastIndexOf('/');
    await this.ecrire(chemin.slice(0, i), [[chemin.slice(i + 1), doc]]);
  }
}
