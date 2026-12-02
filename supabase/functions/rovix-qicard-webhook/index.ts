// QiCard webhook. A payment is trusted only after RSA-SHA256 verification.
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

function pemBytes(pem: string): Uint8Array {
  const b64 = pem.replace(/-----BEGIN PUBLIC KEY-----|-----END PUBLIC KEY-----|\s/g, "");
  return Uint8Array.from(atob(b64), c => c.charCodeAt(0));
}

async function verifyQiSignature(payload: Record<string, unknown>, signature: string, pem: string) {
  const fields = [
    String(payload.paymentId || "-"),
    payload.amount ? String(payload.amount) + ".000" : "-",
    String(payload.currency || "-"),
    String(payload.creationDate || "-"),
    String(payload.status || "-"),
  ];
  const data = new TextEncoder().encode(fields.join("|"));
  const key = await crypto.subtle.importKey(
    "spki", pemBytes(pem), { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["verify"],
  );
  const sig = Uint8Array.from(atob(signature), c => c.charCodeAt(0));
  return await crypto.subtle.verify("RSASSA-PKCS1-v1_5", key, sig, data);
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const pem = Deno.env.get("QICARD_WEBHOOK_PUBLIC_KEY");
  if (!pem) return json({ error: "Webhook verification key is not configured" }, 503);

  const signature = req.headers.get("X-Signature");
  if (!signature) return json({ error: "Missing signature" }, 401);
  let p: Record<string, unknown>;
  try { p = await req.json(); } catch { return json({ error: "Invalid JSON" }, 400); }

  try {
    if (!await verifyQiSignature(p, signature, pem)) return json({ error: "Invalid signature" }, 401);
  } catch {
    return json({ error: "Signature verification failed" }, 401);
  }

  if (p.currency !== "IQD" || !p.paymentId || !p.status || !Number.isFinite(Number(p.amount))) {
    return json({ error: "Invalid payment payload" }, 400);
  }
  const headers = { apikey: serviceKey, Authorization: `Bearer ${serviceKey}`, "Content-Type": "application/json" };
  const lookup = await fetch(
    `${supabaseUrl}/rest/v1/payment_transactions?provider=eq.qicard&provider_payment_id=eq.${encodeURIComponent(String(p.paymentId))}&select=id,order_id,amount,status`,
    { headers },
  );
  if (!lookup.ok) return json({ error: "Lookup failed" }, 500);
  const rows = await lookup.json();
  if (rows.length !== 1) return json({ error: "Unknown payment" }, 404);
  const tx = rows[0];
  if (Math.abs(Number(tx.amount) - Number(p.amount)) > 0.001) return json({ error: "Amount mismatch" }, 400);

  const status = String(p.status).toUpperCase();
  const mapped = status === "SUCCESS" ? "succeeded"
    : status === "FAILED" || status === "AUTHENTICATION_FAILED" ? "failed"
    : status === "CREATED" ? "processing" : null;
  if (!mapped) return json({ error: "Unsupported payment status" }, 400);
  if (tx.status === "succeeded" && mapped !== "succeeded") return json({ received: true });
  const update = await fetch(`${supabaseUrl}/rest/v1/payment_transactions?id=eq.${tx.id}`, {
    method: "PATCH", headers,
    body: JSON.stringify({
      status: mapped, provider_payload: p, updated_at: new Date().toISOString(),
    }),
  });
  if (!update.ok) return json({ error: "Could not update transaction" }, 500);
  // Deliberately do not change orders.status here; fulfilment must be gated
  // by the verified payment_transactions.succeeded state.
  return json({ received: true });
});
