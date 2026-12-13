// supabase/functions/translate/index.ts
// Déploiement : supabase functions deploy translate
// Secret      : supabase secrets set ANTHROPIC_API_KEY=sk-ant-...
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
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
      temperature: 0,
      max_tokens: 1000,
      messages: [{ role: "user", content: String(prompt).slice(0, 8000) }],
    }),
  });
  const j = await r.json();
  return new Response(JSON.stringify({ text: j.content?.[0]?.text ?? "" }), {
    headers: { ...cors, "content-type": "application/json" },
  });
});
