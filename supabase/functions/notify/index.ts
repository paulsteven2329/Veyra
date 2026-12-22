import { createClient } from "npm:@supabase/supabase-js@2";
import { JWT } from "npm:google-auth-library@9";

const env = (key: string) => Deno.env.get(key)!;
const db = createClient(env("SUPABASE_URL"), env("SUPABASE_SERVICE_ROLE_KEY"));
const account = JSON.parse(env("FCM_ACCOUNT"));
const auth = new JWT({
  email: account.client_email,
  key: account.private_key,
  scopes: ["https://www.googleapis.com/auth/firebase.messaging"],
});

Deno.serve(async (req) => {
  if (!env("HOOK_SECRET") || req.headers.get("x-veyra-secret") !== env("HOOK_SECRET")) {
    return new Response("Denied", { status: 403 });
  }
  try {
    const { table, type, record, schema } = await req.json();
    if (schema !== "public" || type !== "INSERT" || table !== "direct_messages") {
      return new Response("Unsupported event", { status: 400 });
    }
    const { data: row } = await db.from("direct_messages").select()
      .eq("id", record.id).single().throwOnError();
    const { data: pair } = await db.from("connection_requests").select()
      .eq("id", row.connection_id).eq("status", "accepted").single().throwOnError();
    const sender = row.sender_id;
    const recipient = pair.requester_id === sender ? pair.recipient_id : pair.requester_id;
    if (![pair.requester_id, pair.recipient_id].includes(sender)) {
      return new Response("No recipients");
    }
    const { data: blocks } = await db.from("blocked_users").select("owner_id")
      .or(`and(owner_id.eq.${sender},user_id.eq.${recipient}),and(owner_id.eq.${recipient},user_id.eq.${sender})`)
      .throwOnError();
    if (blocks.length) return new Response("No recipients");
    const { data: muted } = await db.from("chat_mutes").select("user_id")
      .eq("target", row.connection_id).eq("user_id", recipient).throwOnError();
    if (muted.length) return new Response("No recipients");
    const { data: devices } = await db.from("device_push_tokens").select("token,previews")
      .eq("user_id", recipient).throwOnError();
    const { token } = await auth.getAccessToken();
    const results = await Promise.all(devices.map(async (device) => {
      const preview = device.previews === true;
      const response = await fetch(
        "https://fcm.googleapis.com/v1/projects/" + account.project_id + "/messages:send",
        {
          method: "POST",
          headers: { Authorization: "Bearer " + token, "Content-Type": "application/json" },
          body: JSON.stringify({
            message: {
              token: device.token,
              notification: { title: "Veyra", body: preview ? row.body.slice(0, 120) : "New message" },
              android: { notification: { visibility: preview ? "PUBLIC" : "PRIVATE" } },
            },
          }),
        },
      );
      await response.body?.cancel();
      return response.ok;
    }));
    return new Response("Processed", { status: results.every(Boolean) ? 200 : 502 });
  } catch {
    return new Response("Notification failed", { status: 500 });
  }
});
