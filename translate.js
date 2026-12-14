// À placer dans le projet Vercel : /api/translate.js (à côté de index.html)
// Variable d'environnement Vercel : ANTHROPIC_API_KEY  (Settings > Environment Variables), puis redéployer.
// Même domaine que l'application => aucun problème CORS.

const SUPABASE_URL = "https://mifbkqeoeoeusejmgcrk.supabase.co";
const SUPABASE_KEY = "sb_publishable_znrEnsO2YyzxsR5gBGrObQ_IAuOo05E";

module.exports = async (req, res) => {
  if (req.method !== "POST") return res.status(405).json({ error: "méthode non autorisée" });
  try {
    // L'appelant doit être un utilisateur connecté (compte ou connexion anonyme)
    const auth = req.headers.authorization || "";
    const u = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
      headers: { Authorization: auth, apikey: SUPABASE_KEY },
    });
    if (!auth || !u.ok) return res.status(401).json({ error: "non connecté" });

    if (!process.env.ANTHROPIC_API_KEY) return res.status(500).json({ error: "ANTHROPIC_API_KEY manquante sur Vercel" });
    const { prompt } = req.body || {};
    if (!prompt) return res.status(400).json({ error: "prompt manquant" });

    const r = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST",
      headers: {
        "x-api-key": process.env.ANTHROPIC_API_KEY,
        "anthropic-version": "2023-06-01",
        "content-type": "application/json",
      },
      body: JSON.stringify({
        model: "claude-sonnet-5-5",
        max_tokens: 1000,
        messages: [{ role: "user", content: String(prompt).slice(0, 8000) }],
      }),
    });
    const j = await r.json();
    if (!r.ok) return res.status(502).json({ error: (j.error && j.error.message) || "erreur IA" });
    return res.status(200).json({ text: (j.content && j.content[0] && j.content[0].text) || "" });
  } catch (e) {
    return res.status(500).json({ error: String(e) });
  }
};
