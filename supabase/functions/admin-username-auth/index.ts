import { createClient } from "npm:@supabase/supabase-js@2";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (data: unknown, status = 200) => new Response(JSON.stringify(data), {
  status, headers: { ...cors, "Content-Type": "application/json" },
});
const internalEmail = (u: string) => `${u.toLowerCase()}@admin.tabriz-shose.invalid`;
const setupHash = "cd8e74e34bfc011709dc95133946bb2d838ad157a9f45596c861ce64bde04489";
async function sha256(value: string) {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return [...new Uint8Array(digest)].map(x => x.toString(16).padStart(2, "0")).join("");
}
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply({ error: "Method not allowed" }, 405);
  let createdUserId: string | null = null;
  try {
    const body = await req.json();
    const url = Deno.env.get("SUPABASE_URL");
    const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const anon = Deno.env.get("SUPABASE_ANON_KEY");
    if (!url || !service || !anon) return reply({ error: "تنظیمات سرور Supabase ناقص است." }, 500);
    const root = createClient(url, service, { auth: { persistSession: false, autoRefreshToken: false } });
    const action = String(body.action || "login");

    if (action === "setup") {
      if (typeof body.setup_secret !== "string" || await sha256(body.setup_secret) !== setupHash)
        return reply({ error: "کد راه‌اندازی مدیر نامعتبر است." }, 403);
      const username = String(body.username || "");
      const password = String(body.password || "");
      if (!/^[A-Za-z0-9_]{3,40}$/.test(username) || password.length < 12)
        return reply({ error: "نام کاربری باید ۳ تا ۴۰ کاراکتر انگلیسی و رمز حداقل ۱۲ کاراکتر باشد." }, 400);
      const { data: existing, error: checkError } = await root.from("ts_admin_accounts").select("user_id").limit(1).maybeSingle();
      if (checkError) throw new Error(`بررسی حساب مدیر ناموفق بود: ${checkError.message}`);
      if (existing) return reply({ error: "حساب مدیر قبلاً ساخته شده است. از بخش ورود استفاده کن." }, 409);
      const { data: created, error: createError } = await root.auth.admin.createUser({
        email: internalEmail(username), password, email_confirm: true,
        app_metadata: { role: "admin" }, user_metadata: { admin_username: username },
      });
      if (createError || !created.user) throw new Error(`ساخت کاربر مدیر ناموفق بود: ${createError?.message || "unknown auth error"}`);
      createdUserId = created.user.id;
      const { error: insertError } = await root.from("ts_admin_accounts").insert({ user_id: created.user.id, username });
      if (insertError) throw new Error(`ثبت نام کاربری مدیر ناموفق بود: ${insertError.message}`);
      return reply({ ok: true, message: "حساب مدیر با موفقیت ساخته شد. اکنون وارد پنل شو." });
    }

    if (action === "login") {
      const username = String(body.username || "");
      const password = String(body.password || "");
      if (!/^[A-Za-z0-9_]{3,40}$/.test(username) || !password)
        return reply({ error: "نام کاربری یا رمز اشتباه است." }, 400);
      const { data: account, error: lookupError } = await root.from("ts_admin_accounts").select("user_id,username").eq("username", username).maybeSingle();
      if (lookupError) throw new Error(`خطای جستجوی مدیر: ${lookupError.message}`);
      if (!account) return reply({ error: "نام کاربری یا رمز اشتباه است." }, 401);
      const client = createClient(url, anon, { auth: { persistSession: false, autoRefreshToken: false } });
      const { data, error } = await client.auth.signInWithPassword({ email: internalEmail(account.username), password });
      if (error || !data.session || data.user?.app_metadata?.role !== "admin")
        return reply({ error: "نام کاربری یا رمز اشتباه است." }, 401);
      return reply({ access_token: data.session.access_token, refresh_token: data.session.refresh_token });
    }

    if (action === "change") {
      const auth = req.headers.get("Authorization") || "";
      const caller = createClient(url, anon, { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });
      const { data, error: userError } = await caller.auth.getUser();
      const user = data.user;
      if (userError || !user || user.app_metadata?.role !== "admin") return reply({ error: "دسترسی مدیر لازم است." }, 401);
      const username = String(body.new_username || "");
      const password = String(body.new_password || "");
      if (!/^[A-Za-z0-9_]{3,40}$/.test(username)) return reply({ error: "نام کاربری باید ۳ تا ۴۰ کاراکتر انگلیسی باشد." }, 400);
      if (password && password.length < 12) return reply({ error: "رمز جدید باید حداقل ۱۲ کاراکتر باشد." }, 400);
      const updates: Record<string, unknown> = { email: internalEmail(username), email_confirm: true, user_metadata: { ...user.user_metadata, admin_username: username } };
      if (password) updates.password = password;
      const { error: updateError } = await root.auth.admin.updateUserById(user.id, updates);
      if (updateError) return reply({ error: updateError.message.toLowerCase().includes("already") ? "این نام کاربری قبلاً استفاده شده است." : `تغییر حساب مدیر ناموفق بود: ${updateError.message}` }, 400);
      const { error: renameError } = await root.from("ts_admin_accounts").update({ username, updated_at: new Date().toISOString() }).eq("user_id", user.id);
      if (renameError) throw new Error(`تغییر نام مدیر ناموفق بود: ${renameError.message}`);
      return reply({ ok: true, message: "مشخصات مدیر تغییر کرد. برای ورود بعدی از مشخصات جدید استفاده کن." });
    }
    return reply({ error: "درخواست نامعتبر است." }, 400);
  } catch (e) {
    const message = e instanceof Error ? e.message : String(e);
    console.error("admin-username-auth error", message);
    if (createdUserId) {
      try {
        const url = Deno.env.get("SUPABASE_URL")!;
        const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
        await createClient(url, service, { auth: { persistSession: false } }).auth.admin.deleteUser(createdUserId);
      } catch (cleanupError) { console.error("admin cleanup error", cleanupError); }
    }
    return reply({ error: "خطای سرویس مدیر", detail: message }, 500);
  }
});
