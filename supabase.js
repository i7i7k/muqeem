/**
 * عميل Supabase مصغّر مبني بالكامل على fetch — بدون أي CDN أو مكتبة خارجية.
 * نفس فكرة العميل المستخدم بمشروع سدائف: يدعم from().select/insert/update/delete
 * بشكل قابل للتسلسل (Chainable) + مصادقة OTP عبر الجوال.
 *
 * الاستخدام:
 *   const db = createSupabaseClient(CONFIG.SUPABASE_URL, CONFIG.SUPABASE_ANON_KEY);
 *   const { data, error } = await db.from('rooms').select('*').eq('property_id', id);
 */

function createSupabaseClient(url, anonKey) {
  if (!url || !anonKey || url.includes("YOUR_PROJECT")) {
    console.warn("⚠️ Supabase غير مهيأ — عدّل القيم في config.js");
  }

  const REST = url.replace(/\/$/, "") + "/rest/v1";
  const AUTH = url.replace(/\/$/, "") + "/auth/v1";

  // ---------- إدارة الجلسة محلياً ----------
  const SESSION_KEY = "muqeem_session";
  function saveSession(session) {
    try { window.localStorage.setItem(SESSION_KEY, JSON.stringify(session)); } catch (e) {}
  }
  function getSession() {
    try { return JSON.parse(window.localStorage.getItem(SESSION_KEY) || "null"); } catch (e) { return null; }
  }
  function clearSession() {
    try { window.localStorage.removeItem(SESSION_KEY); } catch (e) {}
  }

  function authHeader() {
    const s = getSession();
    return s && s.access_token ? `Bearer ${s.access_token}` : `Bearer ${anonKey}`;
  }

  async function request(path, opts = {}) {
    const res = await fetch(REST + path, {
      ...opts,
      headers: {
        apikey: anonKey,
        Authorization: authHeader(),
        "Content-Type": "application/json",
        Prefer: opts.prefer || "return=representation",
        ...(opts.headers || {}),
      },
    });
    let body = null;
    try { body = await res.json(); } catch (e) { /* بدون محتوى */ }
    if (!res.ok) {
      return { data: null, error: body || { message: res.statusText, status: res.status } };
    }
    return { data: body, error: null };
  }

  // ---------- Query Builder قابل للتسلسل ----------
  function query(table) {
    let select = "*";
    let filters = [];
    let orderBy = null;
    let limitVal = null;
    let single = false;

    const builder = {
      select(cols) { select = cols || "*"; return builder; },
      eq(col, val) { filters.push(`${col}=eq.${encodeURIComponent(val)}`); return builder; },
      neq(col, val) { filters.push(`${col}=neq.${encodeURIComponent(val)}`); return builder; },
      gt(col, val) { filters.push(`${col}=gt.${encodeURIComponent(val)}`); return builder; },
      lt(col, val) { filters.push(`${col}=lt.${encodeURIComponent(val)}`); return builder; },
      order(col, opts = {}) { orderBy = `${col}.${opts.ascending === false ? "desc" : "asc"}`; return builder; },
      limit(n) { limitVal = n; return builder; },
      single() { single = true; return builder; },

      async run(method, payload) {
        const qs = [];
        if (method === "GET") qs.push(`select=${encodeURIComponent(select)}`);
        qs.push(...filters);
        if (orderBy) qs.push(`order=${orderBy}`);
        if (limitVal) qs.push(`limit=${limitVal}`);
        const path = `/${table}${qs.length ? "?" + qs.join("&") : ""}`;

        const opts = { method };
        if (payload) opts.body = JSON.stringify(payload);
        if (single) opts.headers = { Accept: "application/vnd.pgrst.object+json" };

        const result = await request(path, opts);
        return result;
      },

      // تنفيذ SELECT تلقائياً عند استخدام await مباشرة على البناء (بدون استدعاء صريح)
      then(resolve, reject) {
        this.run("GET").then(resolve, reject);
      },

      async insert(rows) { return builder.run("POST", rows); },
      async update(values) { return builder.run("PATCH", values); },
      async delete() { return builder.run("DELETE"); },
    };
    return builder;
  }

  // ---------- Auth: تسجيل الدخول برقم الجوال (OTP) ----------
  const auth = {
    async signInWithOtp(phone) {
      const res = await fetch(`${AUTH}/otp`, {
        method: "POST",
        headers: { apikey: anonKey, "Content-Type": "application/json" },
        body: JSON.stringify({ phone }),
      });
      if (!res.ok) {
        const err = await res.json().catch(() => ({}));
        return { error: err.msg || err.error_description || "تعذر إرسال رمز التحقق" };
      }
      return { error: null };
    },

    async verifyOtp(phone, token) {
      const res = await fetch(`${AUTH}/verify`, {
        method: "POST",
        headers: { apikey: anonKey, "Content-Type": "application/json" },
        body: JSON.stringify({ phone, token, type: "sms" }),
      });
      const body = await res.json().catch(() => ({}));
      if (!res.ok) {
        return { data: null, error: body.msg || body.error_description || "رمز التحقق غير صحيح" };
      }
      saveSession(body);
      return { data: body, error: null };
    },

    getSession,
    signOut() { clearSession(); },
  };

  return { from: query, auth, _config: { url, anonKey } };
}
