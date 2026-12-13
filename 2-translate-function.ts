// supabase/functions/translate/index.ts
// Déploiement : supabase functions deploy translate --no-verify-jwt
// Secret      : supabase secrets set ANTHROPIC_API_KEY=sk-ant-...
//
// --no-verify-jwt est NÉCESSAIRE : la requête de pré-vérification du navigateur (OPTIONS)
// n'envoie pas de jeton, la passerelle la refuserait et le navigateur bloquerait l'appel (erreur CORS).
// La vérification de l'utilisateur est donc faite ici, dans la fonction, pour les vraies requêtes (POST).

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "content-type": "application/json" } });

Deno.serve(async (req) => {
  // Pré-vérification CORS : toujours répondre 200, sans authentification
  if (req.method === "OPTIONS") return new Response("ok", { status: 200, headers: cors });

  try {
    // L'appelant doit être un utilisateur connecté (compte ou connexion anonyme)
    const auth = req.headers.get("Authorization") ?? "";
    const u = await fetch(`${Deno.env.get("SUPABASE_URL")}/auth/v1/user`, {
      headers: { Authorization: auth, apikey: req.headers.get("apikey") ?? Deno.env.get("SUPABASE_ANON_KEY") ?? "" },
    });
    if (!auth || !u.ok) return json({ error: "non connecté" }, 401);

    const { prompt } = await req.json();
    const r = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST",
      headers: {
        "x-api-key": Deno.env.get("ANTHROPIC_API_KEY")!,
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
    if (!r.ok) return json({ error: j?.error?.message ?? "erreur IA" }, 502);
    return json({ text: j.content?.[0]?.text ?? "" });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
