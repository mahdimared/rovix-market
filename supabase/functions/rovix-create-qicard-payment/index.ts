// Supabase Edge Function: create a QiCard hosted payment.
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const terminalId = Deno.env.get("QICARD_TERMINAL_ID");
  const username = Deno.env.get("QICARD_USERNAME");
  const password = Deno.env.get("QICARD_PASSWORD");
  const notificationUrl = Deno.env.get("QICARD_NOTIFICATION_URL");
  const finishUrl = Deno.env.get("QICARD_FINISH_URL") ?? `${supabaseUrl}/functions/v1/rovix-qicard-finish`;
  const apiBase = Deno.env.get("QICARD_API_BASE") ?? "https://uat-sandbox-3ds-api.qi.iq/api/v1";

  if (!terminalId || !username || !password || !notificationUrl) {
    return json({ error: "QiCard server credentials and callback URLs are not configured" }, 503);
  }

  const auth = req.headers.get("Authorization");
  if (!auth?.startsWith("Bearer ")) return json({ error: "Authentication required" }, 401);

  const userRes = await fetch(`${supabaseUrl}/auth/v1/user`, {
    headers: { apikey: anonKey, Authorization: auth },
  });
  if (!userRes.ok) return json({ error: "Invalid session" }, 401);
  const user = await userRes.json();
  let body: { order_id?: string };
  try { body = await req.json(); } catch { return json({ error: "Invalid JSON" }, 400); }
  if (!body.order_id || !/^[0-9a-f-]{36}$/i.test(body.order_id)) return json({ error: "Invalid order_id" }, 400);

  const headers = { apikey: serviceKey, Authorization: `Bearer ${serviceKey}`, "Content-Type": "application/json" };
  const orderRes = await fetch(
    `${supabaseUrl}/rest/v1/orders?id=eq.${body.order_id}&customer_id=eq.${user.id}&status=eq.pending&select=id,customer_id,total_amount,status`,
    { headers },
  );
  if (!orderRes.ok) return json({ error: "Could not verify order" }, 502);
  const orders = await orderRes.json();
  if (orders.length !== 1) return json({ error: "Pending order not found" }, 404);
  const order = orders[0];
  const amount = Number(order.total_amount);
  if (!Number.isFinite(amount) || amount <= 0) return json({ error: "Invalid order amount" }, 400);

  const requestId = crypto.randomUUID();

  // Reuse a failed/cancelled attempt for this order; never create parallel active payments.
  const existingRes = await fetch(
    `${supabaseUrl}/rest/v1/payment_transactions?order_id=eq.${order.id}&select=id,status`,
    { headers },
  );
  if (!existingRes.ok) return json({ error: "Could not inspect previous payment attempts" }, 502);
  const existingRows = await existingRes.json();
  if (existingRows.length > 1) return json({ error: "Multiple payment records found; support review required" }, 409);

  if (existingRows.length === 1) {
    const previous = existingRows[0];
    if (previous.status !== "failed" && previous.status !== "cancelled") {
      return json({ error: "A payment attempt is already active or completed", payment_status: previous.status }, 409);
    }
    const resetRes = await fetch(
      `${supabaseUrl}/rest/v1/payment_transactions?id=eq.${previous.id}`,
      {
        method: "PATCH",
        headers: { ...headers, Prefer: "return=minimal" },
        body: JSON.stringify({
          provider_payment_id: null,
          payment_url: null,
          amount,
          currency: "IQD",
          status: "pending",
          provider_payload: { requestId },
          updated_at: new Date().toISOString(),
        }),
      },
    );
    if (!resetRes.ok) return json({ error: "Could not reset previous payment attempt" }, 502);
  } else {
    const txRes = await fetch(`${supabaseUrl}/rest/v1/payment_transactions`, {
      method: "POST",
      headers: { ...headers, Prefer: "return=minimal" },
      body: JSON.stringify({
        order_id: order.id, customer_id: user.id, provider: "qicard",
        amount, currency: "IQD", status: "pending", provider_payload: { requestId },
      }),
    });
    if (!txRes.ok) {
      const err = await txRes.text();
      return json({ error: "Could not create payment record", detail: err.slice(0, 300) }, 409);
    }
  }

  const basic = btoa(`${username}:${password}`);
  let gatewayRes: Response;
  try {
    gatewayRes = await fetch(`${apiBase.replace(/\/$/, "")}/payment`, {
      method: "POST",
      headers: {
        "X-Terminal-Id": terminalId,
        Authorization: `Basic ${basic}`,
        "Content-Type": "application/json",
        Accept: "application/json",
      },
      body: JSON.stringify({
        requestId, amount, currency: "IQD", locale: "ar_IQ",
        finishPaymentUrl: finishUrl, notificationUrl, appChannel: true,
      }),
    });
  } catch {
    await fetch(`${supabaseUrl}/rest/v1/payment_transactions?order_id=eq.${order.id}`, {
      method: "PATCH", headers, body: JSON.stringify({ status: "failed" }),
    });
    return json({ error: "QiCard is unreachable" }, 502);
  }

  const gateway = await gatewayRes.json().catch(() => ({}));
  if (!gatewayRes.ok || !gateway.paymentId || !gateway.formUrl) {
    await fetch(`${supabaseUrl}/rest/v1/payment_transactions?order_id=eq.${order.id}`, {
      method: "PATCH", headers, body: JSON.stringify({ status: "failed", provider_payload: { requestId, gatewayError: gateway } }),
    });
    return json({ error: "QiCard did not create the payment" }, 502);
  }

  const updateRes = await fetch(`${supabaseUrl}/rest/v1/payment_transactions?order_id=eq.${order.id}`, {
    method: "PATCH", headers,
    body: JSON.stringify({
      provider_payment_id: gateway.paymentId,
      payment_url: gateway.formUrl,
      status: "processing",
      provider_payload: { requestId, gatewayStatus: gateway.status },
      updated_at: new Date().toISOString(),
    }),
  });
  if (!updateRes.ok) return json({ error: "Payment created but local record update failed; contact support" }, 502);
  return json({ payment_url: gateway.formUrl, payment_id: gateway.paymentId });
});
