Deno.serve((req: Request) => {
  if (req.method !== "GET" && req.method !== "HEAD") {
    return new Response("Method not allowed", { status: 405, headers: { "Allow": "GET, HEAD" } });
  }

  const html = `<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="theme-color" content="#080808">
<title>ROVIX | الرجوع من الدفع</title>
<style>
:root{color-scheme:dark}*{box-sizing:border-box}body{margin:0;min-height:100vh;display:grid;place-items:center;background:#080808;color:#f3e6c9;font-family:system-ui,-apple-system,"Segoe UI",sans-serif;padding:24px}.card{width:min(100%,520px);padding:32px 24px;text-align:center;background:#191919;border:1px solid #d9b66b66;border-radius:22px;box-shadow:0 18px 60px #0008}h1{color:#d9b66b;margin:0 0 16px;font-size:28px}p{line-height:1.9;color:#eee;margin:10px 0}.note{font-size:14px;color:#c8bfae;margin-top:22px}.mark{font-size:42px;color:#d9b66b;margin-bottom:12px}
</style>
</head>
<body><main class="card">
<div class="mark">ROVIX</div>
<h1>تم الرجوع من بوابة الدفع</h1>
<p>ارجع إلى تطبيق ROVIX لمتابعة حالة طلبك.</p>
<p class="note">تأكيد الدفع يتم من خلال إشعار QiCard الآمن إلى خوادمنا، وليس من هذه الصفحة. قد يستغرق تحديث الحالة لحظات.</p>
</main></body></html>`;
  return new Response(req.method === "HEAD" ? null : html, {
    status: 200,
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": "no-store",
      "X-Content-Type-Options": "nosniff",
      "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'",
    },
  });
});
