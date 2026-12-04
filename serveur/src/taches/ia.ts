import { configIA, demandeur } from '../ia/modele.js';

/** L'IA gratuite configurée (Groq ou Ollama) ; arrête la tâche si aucune ne l'est. */
export function iaExigee() {
  const c = configIA();
  if (!c) {
    console.error('Aucune IA : mettez GROQ_API_KEY (Groq, gratuit) ou DBARTI_IA=ollama. Voir serveur/README.md.');
    process.exit(1);
  }
  console.log(`IA : ${c.nom}, modèle ${c.modele}`);
  return demandeur(c);
}
