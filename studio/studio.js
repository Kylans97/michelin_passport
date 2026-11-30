// Mantelier Studio: the admin dashboard (phase 1 of
// docs/Architecture/VENUE_INSIGHTS_AND_SUBSCRIPTIONS_PLAN.md).
//
// Sign-in is the app account plus a code from an authenticator app.
// Everything shown comes from two RPCs, both of which check on the server
// who is asking: admin_studio_report (admin and two-step, 20261101230000)
// and admin_get_member_insights (admin, 20261101210000). is_admin()
// itself requires two-step since 20261101220000. Nothing here is
// a permission check — a found URL shows a sign-in page and nothing else.
//
// All data is written with textContent, never innerHTML: venue and event
// names are venue-supplied text.

import { createClient } from "https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/+esm";
import { change, labelEvery, num, periodWords, share, ticks } from "./format.js";
import { SMALL, historyNote, websiteProblem, websiteTiles } from "./website.js";

const { supabaseUrl, supabaseAnonKey } = window.STUDIO_CONFIG;

// Session lives in this tab only: closing it signs you out.
const supabase = createClient(supabaseUrl, supabaseAnonKey, {
  auth: { storage: window.sessionStorage, persistSession: true, autoRefreshToken: true },
});

const views = ["login", "enroll", "verify", "denied", "dashboard"];
const $ = (id) => document.getElementById(id);

function show(name) {
  for (const v of views) $(`view-${v}`).hidden = v !== name;
}

function el(tag, props = {}, ...children) {
  const node = document.createElement(tag);
  for (const [k, v] of Object.entries(props)) {
    if (k === "class") node.className = v;
    else if (k === "text") node.textContent = v;
    else node.setAttribute(k, v);
  }
  for (const c of children) if (c != null) node.append(c);
  return node;
}

// ---------------------------------------------------------------- sign-in

let enrollFactorId = null;

async function route() {
  const { data: { session } } = await supabase.auth.getSession();
  if (!session) return show("login");

  // is_admin() is true only after the code (20261101220000). Before it,
  // admin_two_step_pending() says whether this is an admin still owing
  // the code, so a member who isn't one is never asked to set up an
  // authenticator for nothing. The report checks again on the server;
  // this only picks the screen.
  const { data: admin } = await supabase.rpc("is_admin");
  let allowed = admin === true;
  if (!allowed) {
    const { data: pending } = await supabase.rpc("admin_two_step_pending");
    allowed = pending === true;
  }
  if (!allowed) return show("denied");

  const { data: aal, error } = await supabase.auth.mfa.getAuthenticatorAssuranceLevel();
  if (error) return fail("login-error", error.message, "login");

  if (aal.currentLevel === "aal2") return openDashboard();
  if (aal.nextLevel === "aal2") {
    show("verify");
    $("verify-code").focus();
    return;
  }
  return startEnroll();
}

async function startEnroll() {
  // A half-finished set-up from an earlier visit is removed first, so
  // the QR code on screen is always the one that will be checked.
  const { data: factors } = await supabase.auth.mfa.listFactors();
  for (const f of factors?.all ?? []) {
    if (f.status !== "verified") await supabase.auth.mfa.unenroll({ factorId: f.id });
  }
  const { data, error } = await supabase.auth.mfa.enroll({
    factorType: "totp",
    friendlyName: "Mantelier Studio",
  });
  if (error) return fail("login-error", `Two-step sign-in could not start: ${error.message}`, "login");
  enrollFactorId = data.id;
  $("enroll-qr").src = data.totp.qr_code;
  $("enroll-secret").textContent = data.totp.secret;
  show("enroll");
  $("enroll-code").focus();
}

function fail(errorId, message, view) {
  if (view) show(view);
  $(errorId).textContent = message;
}

$("login-form").addEventListener("submit", async (e) => {
  e.preventDefault();
  const button = e.submitter;
  button.disabled = true;
  $("login-error").textContent = "";
  const { error } = await supabase.auth.signInWithPassword({
    email: $("login-email").value.trim(),
    password: $("login-password").value,
  });
  button.disabled = false;
  if (error) return fail("login-error", "Email or password is not right.");
  $("login-password").value = "";
  route();
});

$("enroll-form").addEventListener("submit", async (e) => {
  e.preventDefault();
  const { error } = await supabase.auth.mfa.challengeAndVerify({
    factorId: enrollFactorId,
    code: $("enroll-code").value.trim(),
  });
  if (error) return fail("enroll-error", "That code didn't match. Try the newest one.");
  $("enroll-code").value = "";
  route();
});

$("verify-form").addEventListener("submit", async (e) => {
  e.preventDefault();
  const { data: factors } = await supabase.auth.mfa.listFactors();
  const totp = factors?.totp?.[0];
  if (!totp) return startEnroll();
  const { error } = await supabase.auth.mfa.challengeAndVerify({
    factorId: totp.id,
    code: $("verify-code").value.trim(),
  });
  if (error) return fail("verify-error", "That code didn't match. Try the newest one.");
  $("verify-code").value = "";
  route();
});

document.addEventListener("click", async (e) => {
  if (e.target.closest("[data-action='sign-out']")) {
    await supabase.auth.signOut();
    show("login");
  }
});

// -------------------------------------------------------------- dashboard

let countryNames = null;

async function loadCountries() {
  if (countryNames) return countryNames;
  const { data } = await supabase.from("countries").select("country_code, name, flag_emoji");
  countryNames = Object.fromEntries((data ?? []).map((c) => [c.country_code, c]));
  return countryNames;
}

function countryLabel(code) {
  if (!code || code === "none") return "Not given";
  const c = countryNames?.[code];
  return c ? `${c.flag_emoji ?? ""} ${c.name}`.trim() : code;
}

async function openDashboard() {
  show("dashboard");
  await load();
}

// ---- the period, one control for Overview and Website

let days = 30;
let loadedDays = null;

document.querySelectorAll("#period-control [data-days]").forEach((b) =>
  b.addEventListener("click", () => {
    const d = Number(b.dataset.days);
    if (d === days) return;
    days = d;
    document.querySelectorAll("#period-control [data-days]").forEach((x) => {
      x.classList.toggle("is-on", x === b);
      x.setAttribute("aria-checked", String(x === b));
    });
    if (activeTab === "website") loadWebsite();
    else load();
  }),
);

const shortDate = (d) => new Date(d).toLocaleDateString("en-GB", { day: "numeric", month: "short" });
const stamp = (d) => new Date(d).toLocaleString("en-GB", { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });

// ---- building blocks: headline numbers, lists, charts, tables

const NS = "http://www.w3.org/2000/svg";
function svg(tag, attrs = {}) {
  const node = document.createElementNS(NS, tag);
  for (const [k, v] of Object.entries(attrs)) node.setAttribute(k, v);
  return node;
}

function badge(c) {
  return c ? el("span", { class: `delta ${c.dir}`, text: c.text, title: c.title }) : null;
}

function empty(target, text) {
  target.replaceChildren(el("div", { class: "empty" }, el("p", { text })));
}

/** Grey shapes where a panel's content will be, while it loads. */
function skeleton(target, kind) {
  if (kind === "chart") return target.replaceChildren(el("div", { class: "sk sk-chart" }));
  const widths = [86, 70, 58, 40, 24];
  target.replaceChildren(el("div", { class: "sk-rows" }, ...widths.map((w) => {
    const bar = el("div", { class: "sk" });
    bar.style.width = `${w}%`;
    return bar;
  })));
}

/** Headline numbers: [{ label, value, display, delta, detail, spark }]. */
function kpis(target, tiles) {
  target.style.setProperty("--n", tiles.length);
  target.dataset.n = tiles.length;
  target.replaceChildren(...tiles.map((t) => {
    const detail = el("div", { class: "d" }, badge(t.delta), t.detail ? el("span", { text: t.detail }) : null);
    return el("div", { class: "kpi" },
      el("div", { class: "k", text: t.label }),
      el("div", { class: `v${t.small ? " small" : ""}`, text: t.display ?? num(t.value) }),
      detail.childNodes.length ? detail : null,
      t.spark?.length > 1 ? el("div", { class: "spark", "aria-hidden": "true" }, sparkline(t.spark)) : null,
    );
  }));
}

function kpiSkeleton(target, count) {
  target.style.setProperty("--n", count);
  target.dataset.n = count;
  target.replaceChildren(...Array.from({ length: count }, () =>
    el("div", { class: "kpi" }, el("div", { class: "k", text: " " }), el("div", { class: "sk" }))));
}

/** The quieter numbers under the headline: [{ label, value, extra }]. */
function strip(target, items) {
  target.replaceChildren(...items.map((i) =>
    el("div", {}, el("b", { text: num(i.value) }), el("span", { text: i.label }), i.extra ? el("small", { text: i.extra }) : null)));
}

/** A number in a panel's corner, with its change: "1,240 searches in 30 days ▲ 12%". */
function panelStat(id, value, words, delta) {
  const target = $(id);
  if (value == null) return target.replaceChildren();
  target.replaceChildren(...[el("b", { text: num(value) }), words, delta ? el("br") : null, badge(delta)].filter(Boolean));
}

function sparkline(values) {
  const W = 200, H = 30;
  const vs = values.map((v) => v ?? 0);
  const max = Math.max(...vs), min = Math.min(...vs);
  const x = (i) => 2 + ((W - 4) * i) / (vs.length - 1);
  const y = (v) => H - 3 - ((H - 6) * (v - min)) / (max - min || 1);
  const node = svg("svg", { viewBox: `0 0 ${W} ${H}`, preserveAspectRatio: "none" });
  node.append(
    svg("path", {
      d: vs.map((v, i) => `${i ? "L" : "M"}${x(i).toFixed(1)},${y(v).toFixed(1)}`).join(""),
      fill: "none", stroke: "var(--bar-soft)", "stroke-width": 1.5, "vector-effect": "non-scaling-stroke",
    }),
    svg("circle", { cx: x(vs.length - 1), cy: y(vs[vs.length - 1]), r: 2.5, fill: "var(--green-mid)" }),
  );
  return node;
}

/**
 * A ranked list with a thin bar per row. Rows: { label, sub, value, extra };
 * a null value is a group under 5: greyed, no bar. With share, each row
 * also shows its part of the total. Longer than top: the rest behind
 * "Show all".
 */
function renderBars(target, rows, emptyText = "Nothing in this period.", { share: withShare = false, top = 8 } = {}) {
  if (!rows.length) return empty(target, emptyText);
  const max = Math.max(...rows.map((r) => r.value ?? 0), 1);
  const total = rows.reduce((sum, r) => sum + (r.value ?? 0), 0);
  const list = el("div", { class: "rank" });
  const draw = (all) => {
    const shown = all ? rows : rows.slice(0, top);
    list.replaceChildren(...shown.map((r) => {
      const hidden = r.value == null;
      const label = el("span", { class: "label", title: r.label }, r.label,
        r.extra ? el("small", { text: ` · ${r.extra}` }) : null,
        r.sub ? el("span", { class: "path", text: r.sub }) : null);
      const fill = el("div", { class: "fill" });
      fill.style.width = `${((r.value ?? 0) / max) * 100}%`;
      return el("div", { class: `row${hidden ? " hidden" : ""}` },
        label,
        el("span", { class: "val", text: hidden ? "fewer than 5" : num(r.value) }),
        el("span", { class: "pct", text: withShare && !hidden ? share(r.value, total) : "" }),
        hidden ? null : el("div", { class: "track" }, fill),
      );
    }));
    if (rows.length > top) {
      const more = el("button", { type: "button", class: "more", text: all ? "Show fewer" : `Show all ${rows.length}` });
      more.addEventListener("click", () => draw(!all));
      list.append(more);
    }
  };
  draw(false);
  target.replaceChildren(list);
}

// ---- the tooltip, shared by every chart

const tip = $("tip");
function showTip(node, value, line) {
  const r = node.getBoundingClientRect();
  tip.replaceChildren(el("b", { text: value }), line);
  tip.hidden = false;
  const half = tip.offsetWidth / 2 + 8;
  tip.style.left = `${Math.min(Math.max(r.left + r.width / 2, half), window.innerWidth - half)}px`;
  tip.style.top = `${r.top}px`;
}
const hideTip = () => { tip.hidden = true; };
window.addEventListener("scroll", hideTip, { passive: true });

/**
 * Charts are drawn at the width they will show at, so their text stays
 * at its real size instead of shrinking with a scaled picture.
 */
function chartWidth(target) {
  return Math.max(Math.round(target.clientWidth || target.parentElement?.clientWidth || 560), 280);
}

/** Gridlines and their numbers; returns the y scale. */
function axes(node, W, H, padL, padB, padT, max) {
  const marks = ticks(max);
  const top = marks[marks.length - 1];
  const y = (v) => padT + (H - padB - padT) * (1 - v / top);
  for (const t of marks) {
    node.append(svg("line", { x1: padL, x2: W, y1: y(t), y2: y(t), class: t ? "gridline" : "baseline" }));
    const text = svg("text", { x: padL - 10, y: y(t) + 4.5, "text-anchor": "end", class: "axis" });
    text.textContent = num(t);
    node.append(text);
  }
  return y;
}

/**
 * Columns, one per row. [label](row, long) names the column; a null value
 * is a group under 5, drawn as a hairline. With partial, the last column
 * is the period still running, drawn lighter and named as such.
 */
function renderColumns(target, rows, key, label, { partial = null, emptyText = "Nothing to show yet." } = {}) {
  if (!rows.some((r) => r[key] !== 0)) return empty(target, emptyText);
  const W = chartWidth(target), H = 240, padL = 52, padB = 30, padT = 12;
  const values = rows.map((r) => r[key]);
  const node = svg("svg", { viewBox: `0 0 ${W} ${H}`, role: "img" });
  const y = axes(node, W, H, padL, padB, padT, Math.max(...values.map((v) => v ?? 0)));
  const step = (W - padL) / values.length;
  const show = labelEvery(values.length, Math.max(3, Math.floor(W / 90)));
  values.forEach((v, i) => {
    const x = padL + i * step + step * 0.2;
    const w = step * 0.6;
    const hidden = v == null;
    const isPartial = partial && i === values.length - 1;
    const top = hidden ? H - padB - 2 : Math.min(y(v), H - padB - 2);
    const col = svg("rect", {
      x, y: top, width: w, height: H - padB - top, rx: Math.min(3, w / 3),
      class: `col${hidden ? " hidden" : ""}${isPartial ? " partial" : ""}`,
    });
    const hit = svg("rect", { x: padL + i * step, y: padT, width: step, height: H - padB - padT, fill: "transparent" });
    hit.addEventListener("mouseenter", () => {
      col.classList.add("is-hot");
      showTip(col, hidden ? "fewer than 5" : num(v), `${label(rows[i], true)}${isPartial ? " · so far" : ""}`);
    });
    hit.addEventListener("mouseleave", () => { col.classList.remove("is-hot"); hideTip(); });
    node.append(col, hit);
    if (show(i)) {
      const text = svg("text", { x: x + w / 2, y: H - 6, "text-anchor": "middle", class: "axis" });
      text.textContent = label(rows[i], false);
      node.append(text);
    }
  });
  const last = values[values.length - 1];
  node.setAttribute("aria-label", `Column chart, ${values.length} columns, the last ${last == null ? "fewer than 5" : num(last)}`);
  target.className = "chart";
  const legend = partial
    ? el("div", { class: "legend" },
      el("span", {}, swatch("var(--green-mid)"), "Complete"),
      el("span", {}, swatch("var(--bar-soft)"), partial))
    : null;
  target.replaceChildren(...[legend, node].filter(Boolean));
}

function swatch(color) {
  const i = el("i");
  i.style.background = color;
  return i;
}

/** A line over a soft area, for a running total; hover shows each point. */
function renderLine(target, rows, key, label) {
  if (!rows.length) return empty(target, "Nothing to show yet.");
  const W = chartWidth(target), H = 240, padL = 52, padB = 30, padT = 12;
  const values = rows.map((r) => r[key] ?? 0);
  const node = svg("svg", { viewBox: `0 0 ${W} ${H}`, role: "img" });
  const y = axes(node, W, H, padL, padB, padT, Math.max(...values));
  const x = (i) => padL + 8 + ((W - padL - 16) * i) / Math.max(values.length - 1, 1);
  const d = values.map((v, i) => `${i ? "L" : "M"}${x(i).toFixed(1)},${y(v).toFixed(1)}`).join("");
  node.append(
    svg("path", { d: `${d}L${x(values.length - 1)},${H - padB}L${x(0)},${H - padB}Z`, fill: "var(--green-wash)", opacity: 0.7 }),
    svg("path", { d, fill: "none", stroke: "var(--green-mid)", "stroke-width": 2, "stroke-linejoin": "round" }),
    svg("circle", { cx: x(values.length - 1), cy: y(values[values.length - 1]), r: 3.5, fill: "var(--green)" }),
  );
  const show = labelEvery(values.length, Math.max(3, Math.floor(W / 90)));
  rows.forEach((r, i) => {
    if (!show(i)) return;
    const text = svg("text", { x: x(i), y: H - 6, "text-anchor": "middle", class: "axis" });
    text.textContent = label(r, false);
    node.append(text);
  });
  const cross = svg("line", { y1: padT, y2: H - padB, stroke: "var(--line)", visibility: "hidden" });
  const dot = svg("circle", { r: 4, fill: "var(--card)", stroke: "var(--green)", "stroke-width": 2, visibility: "hidden" });
  const hit = svg("rect", { x: padL, y: padT, width: W - padL, height: H - padB - padT, fill: "transparent" });
  node.append(cross, dot, hit);
  hit.addEventListener("mousemove", (e) => {
    const box = node.getBoundingClientRect();
    const px = ((e.clientX - box.left) * W) / box.width;
    const i = Math.max(0, Math.min(values.length - 1, Math.round(((px - padL - 8) / (W - padL - 16)) * (values.length - 1))));
    for (const [a, v] of [["x1", x(i)], ["x2", x(i)]]) cross.setAttribute(a, v);
    dot.setAttribute("cx", x(i));
    dot.setAttribute("cy", y(values[i]));
    cross.setAttribute("visibility", "visible");
    dot.setAttribute("visibility", "visible");
    showTip(dot, num(values[i]), label(rows[i], true));
  });
  hit.addEventListener("mouseleave", () => {
    cross.setAttribute("visibility", "hidden");
    dot.setAttribute("visibility", "hidden");
    hideTip();
  });
  node.setAttribute("aria-label", `Line chart, from ${num(values[0])} to ${num(values[values.length - 1])}`);
  target.className = "chart";
  target.replaceChildren(node);
}

/**
 * A table. Columns: { label, value(row), sort?(row) → number, bar? }.
 * A column with sort gets a header button; bar adds a small bar beside
 * the number. rank numbers the rows; top hides the rest behind "Show all".
 */
function table(target, columns, rows, emptyText, { rank = false, top = Infinity } = {}) {
  if (!rows.length) return empty(target, emptyText);
  let order = rows;
  let sortedBy = null;
  let all = false;
  const maxOf = new Map(columns.filter((c) => c.bar).map((c) => [c, Math.max(...rows.map((r) => c.sort(r) ?? 0), 1)]));
  const tableNode = el("table");
  const more = el("button", { type: "button", class: "more table-more" });
  more.addEventListener("click", () => { all = !all; draw(); });

  const draw = () => {
    const head = el("tr", {}, ...columns.map((c) => {
      const th = el("th", c === sortedBy ? { class: "sorted", "aria-sort": "descending" } : {});
      if (!c.sort) {
        th.textContent = c.label;
        return th;
      }
      const b = el("button", { type: "button", text: `${c.label}${c === sortedBy ? " ↓" : ""}`, title: `Sort by ${c.label.toLowerCase()}` });
      b.addEventListener("click", () => {
        sortedBy = c;
        order = [...rows].sort((a, z) => (c.sort(z) ?? -1) - (c.sort(a) ?? -1));
        draw();
      });
      th.append(b);
      return th;
    }));
    const shown = all ? order : order.slice(0, top);
    const body = shown.map((row, n) =>
      el("tr", {}, ...columns.map((c, ci) => {
        const value = c.value(row);
        const td = el("td");
        if (ci === 0 && rank) td.append(el("span", { class: "r", text: String(n + 1) }));
        if (value instanceof Node) td.append(value);
        else if (c.bar && typeof value === "number") {
          const bar = el("i");
          bar.style.width = `${Math.round((60 * value) / maxOf.get(c))}px`;
          td.append(el("div", { class: "inline" }, bar, num(value)));
        } else td.append(typeof value === "number" ? num(value) : value ?? "");
        if (value === 0) td.classList.add("zero");
        return td;
      })),
    );
    tableNode.replaceChildren(el("thead", {}, head), el("tbody", {}, ...body));
    more.textContent = all ? "Show fewer" : `Show all ${rows.length}`;
    more.hidden = rows.length <= top;
  };
  draw();
  target.replaceChildren(tableNode, more);
}

/** A name with a grey line under it, for the first cell of a row. */
function nameCell(name, where) {
  const cell = document.createDocumentFragment();
  cell.append(el("span", { class: "name", text: name }), el("span", { class: "where", text: where }));
  return cell;
}

const weekLabel = (w, long) => long
  ? `Week of ${new Date(w.week).toLocaleDateString("en-GB", { day: "numeric", month: "long" })}`
  : shortDate(w.week);

const monthLabel = (m, long) => new Date(`${m.month}-01`).toLocaleDateString(
  "en-GB", long ? { month: "long", year: "numeric" } : { month: "short" });

const dayLabel = (d, long) => new Date(`${d.date}T00:00:00Z`).toLocaleDateString(
  "en-GB", long ? { weekday: "long", day: "numeric", month: "long", timeZone: "UTC" } : { day: "numeric", month: "short", timeZone: "UTC" });

function titleCase(s) {
  return (s ?? "").replace(/_/g, " ").replace(/^\w/, (c) => c.toUpperCase());
}

// ---- Overview

const overviewLists = [
  "screens", "explore", "countries", "ages", "trips", "wine-verdicts", "wine-settings",
  "vineyards", "journeys", "wishlist-kinds", "sign-in", "friends", "reach", "news",
  "venues", "events", "top-estates", "social-groups", "social-lists", "social-chapeau",
  "links-kinds", "links-arrivals", "channels", "suggestions", "hottest", "challenges",
];

let loadRequest = 0;

async function load() {
  const d = days;
  const request = ++loadRequest;
  const status = $("status");
  status.className = "asof";
  status.textContent = "Loading…";
  const page = $("tab-overview");
  if (loadedDays == null) {
    kpiSkeleton($("tiles"), 4);
    kpiSkeleton($("wine-tiles"), 2);
    kpiSkeleton($("social-tiles"), 4);
    kpiSkeleton($("links-tiles"), 4);
    skeleton($("chart-members"), "chart");
    skeleton($("chart-active"), "chart");
    overviewLists.forEach((id) => skeleton($(id), "rows"));
  } else {
    page.classList.add("is-loading");
  }

  const [report, insights, features, compare, social] = await Promise.all([
    supabase.rpc("admin_studio_report", { p_days: d }),
    supabase.rpc("admin_get_member_insights"),
    supabase.rpc("admin_studio_features_report", { p_days: d }),
    supabase.rpc("admin_studio_compare", { p_days: d }),
    supabase.rpc("admin_studio_social_report", { p_days: d }),
    loadCountries(),
  ]);
  if (request !== loadRequest) return; // a newer period was picked meanwhile
  page.classList.remove("is-loading");

  if (report.error) {
    const msg = report.error.message ?? "";
    if (msg.includes("not_admin")) return show("denied");
    if (msg.includes("mfa_required")) return route();
    status.className = "asof error";
    status.textContent = `Could not load the studio: ${msg}`;
    return;
  }
  loadedDays = d;

  const r = report.data;
  // The comparison is its own report (20261102170000). Without it, every
  // number still shows, only without its change.
  const cmp = compare.error ? null : compare.data;
  const since = new Date(new Date(r.generated_at).getTime() - r.days * 86400000);
  status.textContent = [
    `Last ${periodWords(r.days)}, ${shortDate(since)} to ${shortDate(r.generated_at)}`,
    cmp ? `compared with the ${periodWords(r.days)} before` : null,
    `updated ${stamp(r.generated_at)}`,
  ].filter(Boolean).join(" · ");

  const delta = (key) => (cmp ? change(cmp.current[key], cmp.previous[key], r.days) : null);
  const inPeriod = `in ${periodWords(r.days)}`;

  renderTiles(r, cmp, delta);
  renderLine($("chart-members"), r.weekly, "members_total", weekLabel);
  renderColumns($("chart-active"), r.weekly, "active_members", weekLabel,
    { partial: "This week so far", emptyText: "No member active in these weeks yet." });

  const screenOpens = r.screens.reduce((sum, s) => sum + s.opens, 0);
  panelStat("screens-stat", screenOpens, `opens ${inPeriod}`, delta("screen_opens"));
  renderBars($("screens"), r.screens.map((s) => ({ label: titleCase(s.screen), value: s.opens, extra: `${num(s.members)} members` })),
    "No screens opened in this period.", { share: true, top: 8 });

  const x = r.explore;
  panelStat("explore-stat", x.searches, `searches ${inPeriod}`, delta("searches"));
  renderBars($("explore"), x.searches || x.filters ? [
    { label: "Searches", value: x.searches, extra: `${num(x.search_members)} members` },
    { label: "Filter changes", value: x.filters, extra: `${num(x.filter_members)} members` },
  ] : [], "No searches or filters in this period.");

  panelStat("venues-stat", cmp?.current.venue_opens ?? null, `venue opens ${inPeriod}`, delta("venue_opens"));
  renderVenues(r.top_venues);
  panelStat("events-stat", cmp?.current.event_opens ?? null, `event opens ${inPeriod}`, delta("event_opens"));
  renderEvents(r.top_events);

  renderInsights(insights.data ?? []);
  panelStat("trips-stat", cmp?.current.trips_planned ?? null, `trips planned ${inPeriod}`, delta("trips_planned"));
  renderBars($("trips"), r.trip_countries.map((t) => ({ label: countryLabel(t.country), value: t.trips })),
    "No upcoming trips yet.", { share: true });
  renderFeatures(features, r.days, delta, cmp);
  renderSocial(social, r.days);
}

function renderTiles(r, cmp, delta) {
  const o = r.overview;
  const w = r.weekly;
  const before = cmp ? `${num(cmp.previous.new_members)} the ${periodWords(r.days)} before` : `in ${periodWords(r.days)}`;
  kpis($("tiles"), [
    {
      label: "Members", value: o.members,
      delta: cmp ? change(cmp.current.members_at_end, cmp.previous.members_at_end, r.days) : null,
      detail: `${num(o.members - o.new_members)} at the start`,
      spark: w.map((x) => x.members_total),
    },
    { label: "New members", value: o.new_members, delta: delta("new_members"), detail: before, spark: w.map((x) => x.new_members) },
    {
      label: "Active members", value: o.active_members, delta: delta("active_members"),
      detail: o.members ? `${Math.round((100 * o.active_members) / o.members)}% of all members` : null,
      spark: w.map((x) => x.active_members),
    },
    {
      label: "Visits recorded", value: o.visits_in_period, delta: delta("visits"),
      detail: `${num(o.visits)} in total`,
    },
  ]);
  const added = (key) => (cmp ? `+${num(cmp.current[key])} in ${periodWords(r.days)}` : null);
  strip($("strip"), [
    { label: "Follows", value: o.follows, extra: added("new_follows") },
    { label: "Wishlist saves", value: o.wishlist, extra: added("wishlist_added") },
    { label: "Trips planned", value: o.trips, extra: added("trips_planned") },
    { label: "Venues with a manager", value: o.managed_venues },
    { label: "Upcoming events", value: o.upcoming_events },
  ]);
}

const typeLabel = { restaurant: "Restaurant", hotel: "Hotel", private_chef: "Private chef" };

function renderVenues(rows) {
  table($("venues"), [
    { label: "Venue", value: (v) => nameCell(v.name ?? "Unknown venue",
      [typeLabel[v.venue_type], v.city, v.country].filter(Boolean).join(" · ")) },
    { label: "Opens", value: (v) => v.opens, sort: (v) => v.opens, bar: true },
    { label: "Members", value: (v) => v.visitors, sort: (v) => v.visitors },
    { label: "Website", value: (v) => v.website, sort: (v) => v.website },
    { label: "Booking", value: (v) => v.booking, sort: (v) => v.booking },
    { label: "Phone", value: (v) => v.phone, sort: (v) => v.phone },
    { label: "Directions", value: (v) => v.directions, sort: (v) => v.directions },
    { label: "New followers", value: (v) => v.follows, sort: (v) => v.follows },
  ], rows, "No venue activity in this period.", { rank: true, top: 10 });
}

const longDate = (d) => new Date(d).toLocaleDateString("en-GB", { day: "numeric", month: "short", year: "numeric" });

function renderEvents(rows) {
  table($("events"), [
    { label: "Event", value: (e) => nameCell(e.name,
      [e.start_date ? longDate(e.start_date) : null, e.city, e.country].filter(Boolean).join(" · ")) },
    { label: "Opens", value: (e) => e.opens, sort: (e) => e.opens, bar: true },
    { label: "Interested", value: (e) => e.interested, sort: (e) => e.interested },
    { label: "Going", value: (e) => e.going, sort: (e) => e.going },
    { label: "Attended", value: (e) => e.attended, sort: (e) => e.attended },
  ], rows, "No event activity in this period.", { rank: true, top: 10 });
}

const ageOrder = ["16-24", "25-34", "35-44", "45-54", "55-64", "65+", "none"];

function renderInsights(rows) {
  const countries = rows
    .filter((r) => r.dimension === "country")
    .sort((a, b) => (b.members ?? 0) - (a.members ?? 0))
    .map((r) => ({ label: countryLabel(r.bucket), value: r.members }));
  const ages = rows
    .filter((r) => r.dimension === "age")
    .sort((a, b) => ageOrder.indexOf(a.bucket) - ageOrder.indexOf(b.bucket))
    .map((r) => ({ label: r.bucket === "none" ? "Not given" : r.bucket, value: r.members }));
  renderBars($("countries"), countries, "No members yet.", { share: true });
  renderBars($("ages"), ages, "No members yet.", { share: true, top: 10 });
}

// ------------------------------------------------- since the first report
//
// admin_studio_features_report (20261101660000): wine, estates, trains and
// ships, wishlist kinds, sign-in, friends, reminders, push and news. If it
// fails (not yet applied, say), these panels say so and the rest of the
// overview stands.

const featurePanels = [
  "wine-verdicts", "wine-settings", "vineyards", "top-estates", "journeys",
  "wishlist-kinds", "sign-in", "friends", "reach", "news",
];

function renderFeatures(res, days, delta, cmp) {
  if (res.error || !res.data) {
    const msg = `Could not load: ${res.error?.message ?? "no data"}`;
    $("wine-tiles").replaceChildren();
    $("wine-strip").replaceChildren();
    featurePanels.forEach((id) => empty($(id), msg));
    return;
  }
  const inPeriod = `in ${periodWords(days)}`;
  const f = res.data;
  const w = f.wine;
  const wines = w.logged_on_visits + w.kept_in_cellar;
  kpis($("wine-tiles"), [
    { label: "Wines logged", value: w.added_in_period, delta: delta("wines_added"), detail: `${inPeriod} · ${num(wines)} in total` },
    { label: "Members logging wine", value: w.members_in_period, delta: delta("wine_members"), detail: `${inPeriod} · ${num(w.members)} in total` },
  ]);
  strip($("wine-strip"), [
    { label: "At a visit", value: w.logged_on_visits },
    { label: "In the Cellar, without a visit", value: w.kept_in_cellar },
    { label: "With a note", value: w.with_note },
    { label: "Linked to an estate", value: w.linked_to_estate },
  ]);
  renderBars($("wine-verdicts"), wines ? [
    { label: "Would drink again", value: w.again },
    { label: "It was fine", value: w.fine },
    { label: "Not for me", value: w.not_for_me },
    { label: "No verdict", value: w.no_verdict },
  ] : [], "No wines logged yet.", { share: true });
  renderBars($("wine-settings"), w.kept_in_cellar ? [
    { label: "At home", value: w.cellar_home },
    { label: "At an estate", value: w.cellar_estate },
    { label: "Somewhere else", value: w.cellar_elsewhere },
  ] : [], "No wines kept without a visit yet.", { share: true });

  const v = f.vineyards;
  panelStat("vineyards-stat", v.visits_in_period, `visits ${inPeriod}`, delta("estate_visits"));
  renderBars($("vineyards"), v.visits || v.wishlist ? [
    { label: "Visits", value: v.visits },
    { label: "Members who visited", value: v.visitors },
    { label: "Wishlist saves", value: v.wishlist },
  ] : [], "No estate visited or saved yet.");
  table($("top-estates"), [
    { label: "Estate", value: (e) => nameCell(e.name, [e.region, countryLabel(e.country)].filter(Boolean).join(" · ")) },
    { label: "Wines", value: (e) => e.wines, sort: (e) => e.wines, bar: true },
    { label: "Visits", value: (e) => e.visits, sort: (e) => e.visits },
    { label: "Wishlist", value: (e) => e.wishlist, sort: (e) => e.wishlist },
  ], f.top_estates, "No estate linked, visited or saved yet.", { rank: true });

  const j = f.journeys;
  panelStat("journeys-stat", j.travels_in_period, `travelled ${inPeriod}`, delta("journey_travels"));
  renderBars($("journeys"), j.travels || j.wishlist ? [
    { label: "Travels", value: j.travels },
    { label: "Travellers", value: j.travellers },
    { label: "Wishlist saves", value: j.wishlist },
    ...j.top.map((t) => ({
      label: t.name, value: t.travels + t.wishlist,
      extra: `${num(t.travels)} travelled, ${num(t.wishlist)} saved`,
    })),
  ] : [], "No train or ship travelled or saved yet.");
  const kindLabel = { restaurant: "Restaurants", hotel: "Hotels", event: "Events", journey: "Trains and ships", vineyard: "Estates" };
  panelStat("wishlist-stat", cmp?.current.wishlist_added ?? null, `added ${inPeriod}`, delta("wishlist_added"));
  renderBars($("wishlist-kinds"), Object.entries(f.wishlist)
    .sort((a, b) => b[1] - a[1])
    .map(([k, n]) => ({ label: kindLabel[k] ?? titleCase(k), value: n })), "No wishlist saves yet.", { share: true });

  const s = f.sign_in;
  renderBars($("sign-in"), s.apple + s.email_code + s.password ? [
    { label: "Apple", value: s.apple, extra: `${num(s.apple_in_period)} new` },
    { label: "Email code", value: s.email_code, extra: `${num(s.email_code_in_period)} new` },
    { label: "Password", value: s.password, extra: `${num(s.password_in_period)} new` },
  ] : [], "No accounts yet.", { share: true });
  const fr = f.friends;
  panelStat("friends-stat", fr.accepted_in_period, `new ${inPeriod}`, delta("friendships"));
  renderBars($("friends"), fr.accepted || fr.pending ? [
    { label: "Friendships", value: fr.accepted },
    { label: "Members with a friend", value: fr.members_with_friends },
    { label: "Requests waiting", value: fr.pending },
  ] : [], "No friendships yet.");
  const b = f.booking, p = f.push;
  renderBars($("reach"), [
    { label: "Booking reminders", value: b.reminders, extra: `${num(b.upcoming)} still to come` },
    { label: "Members with a reminder", value: b.members },
    { label: "Devices for push", value: p.devices, extra: `${num(p.members)} members` },
    { label: "Devices seen in this period", value: p.seen_in_period },
  ]);
  const n = f.news;
  panelStat("news-stat", n.opens, `opens by ${num(n.readers)} readers`, delta("news_opens"));
  renderBars($("news"), n.top.map((a) => ({ label: a.title, value: a.opens, extra: `${num(a.readers)} readers` })),
    "No articles opened in this period.");
}

// ------------------------------------------------ friends, links, profiles
//
// admin_studio_social_report (20261102190000): friends, groups, lists,
// Chapeau, profile channels, suggested venues, and invite links made and
// accepted. If it fails (not applied yet, say), these panels say so and
// the rest of the overview stands.

const socialPanels = ["social-groups", "social-lists", "social-chapeau", "links-kinds", "links-arrivals", "channels", "suggestions", "hottest", "challenges"];
const linkKindNames = { friend: "Friend", visit: "A visit", trip: "A trip", venue: "A venue (from its managers)" };

function renderSocial(res, days) {
  if (res.error || !res.data) {
    const msg = `Could not load: ${res.error?.message ?? "no data"}`;
    for (const id of ["social-tiles", "social-strip", "links-tiles", "channels-stat", "suggestions-stat", "hottest-stat", "challenges-stat"]) $(id).replaceChildren();
    socialPanels.forEach((id) => empty($(id), msg));
    return;
  }
  const s = res.data;
  const c = s.current, p = s.previous, t = s.totals;
  const delta = (key) => change(c[key], p[key], days);
  const inPeriod = `in ${periodWords(days)}`;
  const by = (n, word) => `by ${num(n)} ${word}${n === 1 ? "" : "s"}`;

  kpis($("social-tiles"), [
    { label: "Friend requests", value: c.friend_requests, delta: delta("friend_requests"), detail: `${inPeriod}, ${by(c.friend_requesters, "member")}` },
    { label: "Chapeaus given", value: c.chapeaus, delta: delta("chapeaus"), detail: `${inPeriod}, ${by(c.chapeau_givers, "member")}` },
    { label: "Groups made", value: c.groups_made, delta: delta("groups_made"), detail: inPeriod },
    { label: "Lists made", value: c.lists_made, delta: delta("lists_made"), detail: `${inPeriod}, ${by(c.list_makers, "member")}` },
  ]);
  strip($("social-strip"), [
    { label: "Friendships", value: t.friendships, extra: `+${num(c.friendships)} ${inPeriod}` },
    { label: "Requests waiting", value: t.pending },
    { label: "Groups", value: t.groups },
    { label: "Members in a group", value: t.group_members },
    { label: "Lists", value: t.lists, extra: `${num(t.list_makers)} members` },
  ]);
  renderBars($("social-groups"), [
    { label: "Invites sent", value: c.group_invites },
    { label: "Joined a group", value: c.group_joins },
    { label: "Posts shared", value: c.group_posts },
  ].filter((r) => t.groups), "No groups yet.");
  renderBars($("social-lists"), t.lists ? [
    { label: "Private", value: t.lists_private },
    { label: "Friends", value: t.lists_friends },
    { label: "Anyone with the link", value: t.lists_link },
  ] : [], "No lists yet.", { share: true });
  renderBars($("social-chapeau"), t.chapeaus ? [
    { label: `Given ${inPeriod}`, value: c.chapeaus, extra: by(c.chapeau_givers, "member") },
    { label: "Given in total", value: t.chapeaus, extra: by(t.chapeau_givers, "member") },
  ] : [], "No Chapeau given yet.");

  kpis($("links-tiles"), [
    { label: "Invite links made", value: c.links_made, delta: delta("links_made"), detail: `${inPeriod}, ${by(c.link_makers, "member")}` },
    { label: "Lists shared", value: c.lists_shared, delta: delta("lists_shared"), detail: `${inPeriod}, from a list's Share` },
    { label: "Links accepted", value: c.arrivals, delta: delta("arrivals"), detail: `${inPeriod}, by ${num(c.arrival_members)} ${c.arrival_members === 1 ? "person" : "people"}` },
    { label: "New members through a link", value: c.arrivals_new, delta: delta("arrivals_new"), detail: "account made at most a day before accepting" },
  ]);
  const kindRows = (o) => Object.entries(o).sort((a, b) => b[1] - a[1]).map(([k, n]) => ({ label: linkKindNames[k] ?? titleCase(k), value: n }));
  renderBars($("links-kinds"), kindRows(s.link_kinds), "No invite links made in this period.", { share: true });
  renderBars($("links-arrivals"), kindRows(s.arrival_kinds), "No invite links accepted in this period.", { share: true });

  panelStat("channels-stat", t.any_channel, "members with at least one", null);
  renderBars($("channels"), t.any_channel ? [
    { label: "Instagram", value: t.instagram },
    { label: "YouTube", value: t.youtube },
    { label: "TikTok", value: t.tiktok },
  ] : [], "No member has added a channel yet.");
  const kinds = { restaurant: "Restaurants", hotel: "Hotels", event: "Events" };
  panelStat("suggestions-stat", c.suggestions, `${inPeriod}, ${by(c.suggesters, "member")}`, delta("suggestions"));
  renderBars($("suggestions"), Object.entries(s.suggestion_kinds).sort((a, b) => b[1] - a[1])
    .map(([k, n]) => ({ label: kinds[k] ?? titleCase(k), value: n })), "No venues suggested in this period.", { share: true });

  // Members, not taps: the share who went on to open a place is people
  // who tapped over people who saw it, both counted once each.
  const tapped = c.hottest_seen_members ? Math.round((100 * c.hottest_openers) / c.hottest_seen_members) : null;
  panelStat("hottest-stat", c.hottest_seen_members, `members saw it ${inPeriod}`, delta("hottest_seen_members"));
  renderBars($("hottest"), c.hottest_seen ? [
    { label: "Members who saw it", value: c.hottest_seen_members, extra: `${num(c.hottest_seen)} visits to Community` },
    { label: "Members who tapped a place", value: c.hottest_openers, extra: tapped == null ? null : `${tapped}% of those who saw it` },
    { label: "Places tapped", value: c.hottest_opened },
  ] : [], "Not recorded yet in this period.");
  panelStat("challenges-stat", c.challenges_opened, `opens ${inPeriod}`, delta("challenges_opened"));
  renderBars($("challenges"), c.challenges_opened ? [
    { label: "Opened", value: c.challenges_opened },
    { label: "Members who opened it", value: c.challenges_members },
  ] : [], "Not recorded yet in this period.");
}

// ---- the section index follows the scroll

const indexLinks = [...document.querySelectorAll(".index a")];
const sectionObserver = new IntersectionObserver((entries) => {
  for (const e of entries) {
    if (!e.isIntersecting) continue;
    indexLinks.forEach((a) => a.classList.toggle("is-on", a.getAttribute("href") === `#${e.target.id}`));
  }
}, { rootMargin: "-50px 0px -70% 0px" });
document.querySelectorAll("#tab-overview section.s").forEach((s) => sectionObserver.observe(s));

// ------------------------------------------------------------- Website
//
// mantelier.app's visitors from Cloudflare Web Analytics, through the
// studio-web-analytics Edge Function (it checks admin and two-step first,
// via admin_studio_website_report, 20261101810000). Members signed in on
// the website come from that same report. If Cloudflare's numbers are
// missing, the tab says why and still shows the sign-ins.

let websiteRequest = 0;
const webPanels = ["web-daily", "web-pages", "web-referrers", "web-countries", "web-devices"];

async function loadWebsite() {
  const d = days;
  const request = ++websiteRequest;
  const status = $("web-status");
  status.className = "asof";
  status.textContent = "Loading…";
  const page = $("tab-website");
  if (!$("web-tiles").childNodes.length) {
    kpiSkeleton($("web-tiles"), 4);
    skeleton($("web-daily"), "chart");
    webPanels.slice(1).forEach((id) => skeleton($(id), "rows"));
  } else {
    page.classList.add("is-loading");
  }

  const { data, error } = await supabase.functions.invoke("studio-web-analytics", { body: { days: d } });
  if (request !== websiteRequest) return; // a newer period was picked meanwhile
  page.classList.remove("is-loading");

  if (error) {
    let code = null;
    try { code = (await error.context?.json?.())?.error ?? null; } catch { /* no body */ }
    if (code === "not_admin") return show("denied");
    if (code === "mfa_required") return route();
    status.className = "asof error";
    status.textContent = "Could not load the website numbers. Try again in a few minutes.";
    return;
  }
  renderWebsite(data);
}

function renderWebsite(res) {
  const w = res.website;
  const status = $("web-status");
  status.className = w ? "asof" : "asof error";
  status.textContent = w
    ? [`Last ${periodWords(res.days)}`, `updated ${stamp(res.until)}`, historyNote(w.history_from)].filter(Boolean).join(" · ")
    : websiteProblem(res.website_error);

  // A change in percent only once there are enough visits to mean
  // something (website.js, SMALL); below that the words say so.
  const tiles = websiteTiles(res).map(([label, value, detail], i) => {
    const visits = i === 0 && w && w.visits_before != null && Math.max(w.visits, w.visits_before) >= SMALL;
    const delta = visits ? change(w.visits, w.visits_before, res.days) : null;
    return { label, value, delta, detail: delta ? delta.title : detail };
  });
  kpis($("web-tiles"), tiles);

  if (!w) {
    webPanels.forEach((id) => empty($(id), "No website numbers to show."));
    return;
  }
  if (w.daily.some((d) => d.visits > 0)) {
    renderColumns($("web-daily"), w.daily, "visits", dayLabel, { partial: "Today so far" });
  } else {
    empty($("web-daily"), "No visits in this period.");
  }
  renderBars($("web-pages"), w.pages.map((p) => ({ label: p.label, sub: p.path && p.path !== p.label ? p.path : null, value: p.value })),
    "No pages opened in this period.", { top: 10 });
  renderBars($("web-referrers"), w.referrers, "No visits in this period.", { share: true });
  renderBars($("web-countries"), w.countries, "No visits in this period.", { share: true });
  renderBars($("web-devices"), w.devices, "No visits in this period.", { share: true });
}

// ------------------------------------------------------- Basic and Pro
//
// What one venue would see on each subscription, for showing venues the
// future state. Real venues come from admin_studio_venue_report and
// admin_studio_market_report (20261101240000), already with every group
// under 5 people hidden, exactly as a venue would get them. "Example
// venue" is fictional data, clearly bannered, so a conversation with one
// venue never shows another real venue's numbers. Panels for what isn't
// measured yet carry an "Example" badge whatever venue is chosen.

let activeTab = "overview";
let tierVenue = null; // { report, market, insights, search, example }
let marketCache = null;
let searchCache = null;

const tabHeads = {
  overview: ["Overview", "How members use Mantelier"],
  basic: ["Basic", "What a venue sees on Basic"],
  pro: ["Pro", "What a venue sees on Pro"],
  website: ["Website", "Visitors to mantelier.app"],
};

document.querySelectorAll("[data-tab]").forEach((b) =>
  b.addEventListener("click", () => openTab(b.dataset.tab)),
);

function openTab(tab) {
  activeTab = tab;
  hideTip();
  document.querySelectorAll("[data-tab]").forEach((b) =>
    b.classList.toggle("is-active", b.dataset.tab === tab),
  );
  const tiers = tab === "basic" || tab === "pro";
  $("page-eyebrow").textContent = tabHeads[tab][0];
  $("page-title").textContent = tabHeads[tab][1];
  $("tab-overview").hidden = tab !== "overview";
  $("tab-tiers").hidden = !tiers;
  $("tab-website").hidden = tab !== "website";
  $("status").hidden = tab !== "overview";
  $("web-status").hidden = tab !== "website";
  // Kept in the layout, only made invisible, so the head doesn't jump.
  $("period-control").style.visibility = tiers ? "hidden" : "";
  $("tier-basic").hidden = !tiers;
  $("tier-pro").hidden = tab !== "pro";
  if (tab === "website") {
    loadWebsite();
  } else if (tab === "overview") {
    // The period may have changed while the Website tab was open.
    if (loadedDays !== days) load();
  } else {
    if (!tierVenue) showExample();
    else renderTier();
  }
}

// ---- picker

let searchTimer = null;
$("venue-search").addEventListener("input", (e) => {
  clearTimeout(searchTimer);
  const q = e.target.value.trim();
  if (q.length < 2) {
    $("venue-results").hidden = true;
    return;
  }
  searchTimer = setTimeout(() => findVenues(q), 250);
});

async function findVenues(q) {
  const { data, error } = await supabase.rpc("admin_studio_find_venues", { p_query: q });
  const box = $("venue-results");
  box.hidden = false;
  if (error) return box.replaceChildren(el("p", { class: "empty", text: `Search failed: ${error.message}` }));
  if (!data.length) return box.replaceChildren(el("p", { class: "fine", text: "No venue by that name." }));
  box.replaceChildren(
    ...data.map((v) => {
      const b = el("button", { type: "button" }, v.name,
        el("span", { class: "where", text: [typeLabel[v.venue_type], v.city, v.country].filter(Boolean).join(" · ") }));
      b.addEventListener("click", () => openVenue(v.venue_type, v.venue_id));
      return b;
    }),
  );
}

$("venue-example").addEventListener("click", showExample);

async function openVenue(type, id) {
  $("venue-results").hidden = true;
  $("tier-note").textContent = "Loading…";
  const [report, market, insights, search, scores] = await Promise.all([
    supabase.rpc("admin_studio_venue_report", { p_venue_type: type, p_venue_id: id }),
    marketCache ? Promise.resolve({ data: marketCache }) : supabase.rpc("admin_studio_market_report"),
    supabase.rpc("admin_studio_venue_insights", { p_venue_type: type, p_venue_id: id }),
    searchCache ? Promise.resolve({ data: searchCache }) : supabase.rpc("admin_studio_search_report", { p_days: 90 }),
    supabase.rpc("admin_studio_venue_scores", { p_venue_type: type, p_venue_id: id }),
  ]);
  const error = report.error ?? market.error ?? insights.error ?? search.error ?? scores.error;
  if (error) {
    $("tier-note").textContent = `Could not load: ${error.message}`;
    return;
  }
  marketCache = market.data;
  searchCache = search.data;
  tierVenue = {
    report: report.data, market: market.data, insights: insights.data, search: search.data, scores: scores.data, example: false,
  };
  $("tier-note").textContent =
    "Real numbers, as this venue would see them. Show them to this venue only.";
  renderTier();
}

function showExample() {
  $("venue-results").hidden = true;
  $("venue-search").value = "";
  tierVenue = {
    report: exampleReport(), market: exampleMarket(), insights: exampleInsights(), search: exampleSearch(), scores: exampleScores(), example: true,
  };
  $("tier-note").textContent = "Search a venue for its real numbers, or show the example.";
  renderTier();
}

// ---- rendering

function renderTier() {
  const { report: r, market: m, example } = tierVenue;
  $("example-banner").hidden = !example;
  const v = r.venue;
  $("venue-kind").textContent = typeLabel[v.type] ?? "";
  $("venue-name").textContent = v.name;
  // Gold only for the stars themselves.
  const meta = $("venue-meta");
  meta.replaceChildren();
  const parts = [
    v.cuisine,
    v.stars ? el("span", {}, el("span", { class: "stars", text: "✦".repeat(v.stars), "aria-hidden": "true" }),
      ` ${v.stars} MICHELIN ${v.stars === 1 ? "Star" : "Stars"}`) : null,
    [v.city, countryLabel(v.country)].filter(Boolean).join(", "),
  ].filter(Boolean);
  parts.forEach((p, i) => meta.append(...(i ? [" · ", p] : [p])));

  const since = new Date(tierVenue.insights.tracking_since).toLocaleDateString("en-GB", { day: "numeric", month: "long", year: "numeric" });
  for (const node of document.querySelectorAll(".since")) node.textContent = since;

  renderBasic(r.basic);
  renderBasicInsights(tierVenue.insights);
  if (activeTab === "pro") renderPro(r, m, tierVenue.insights, tierVenue.search);
}

function hiddenNum(n) {
  return n == null ? "fewer than 5" : num(n);
}

function renderBasic(b) {
  const t = b.totals;
  const tile = (label, value, detail) => ({ label, value, detail: value == null ? "fewer than 5" : detail });
  kpis($("basic-tiles"), [
    tile("Visitors", t.visitors_12m, "last 12 months"),
    tile("Followers", t.followers, "in total"),
    tile("Wishlist saves", t.saves, "in total"),
    tile("In Passports", t.visits, "members who recorded a visit"),
    tile("Tapped through", t.tappers_12m, "website, booking, phone, route"),
    {
      label: "Rating", value: t.rating, display: t.rating == null ? "–" : String(t.rating),
      detail: t.raters ? `from ${num(t.raters)} members` : "shown from 3 ratings",
    },
  ]);
  const months = { partial: "This month so far", emptyText: "Nothing in the last 12 months yet." };
  renderColumns($("basic-visitors"), b.monthly, "visitors", monthLabel, months);
  renderColumns($("basic-followers"), b.monthly, "new_followers", monthLabel, months);
  renderColumns($("basic-saves"), b.monthly, "new_saves", monthLabel, months);
  const tapNames = { website: "Website", booking: "Booking", phone: "Phone", directions: "Directions" };
  renderBars($("basic-taps"), b.taps.map((x) => ({ label: tapNames[x.destination] ?? x.destination, value: x.people })),
    "No taps in the last 12 months.", { share: true });
  table($("basic-events"), [
    { label: "Event", value: (e) => nameCell(e.name, [e.start_date ? longDate(e.start_date) : null, e.city].filter(Boolean).join(" · ")) },
    { label: "Viewed", value: (e) => hiddenNum(e.viewers) },
    { label: "Interested", value: (e) => hiddenNum(e.interested) },
    { label: "Going", value: (e) => hiddenNum(e.going) },
    // An event still to come has no attendance yet, not "fewer than 5".
    { label: "Attended", value: (e) => e.start_date && new Date(e.start_date) > new Date() ? "–" : hiddenNum(e.attended) },
  ], b.events, "No events at this venue on Mantelier yet.");
}

function eventCell(e) {
  return nameCell(e.name, e.start_date ? longDate(e.start_date) : "");
}

function renderBasicInsights(x) {
  table($("basic-event-reach"), [
    { label: "Event", value: eventCell },
    { label: "Followers told", value: (e) => hiddenNum(e.notified) },
    { label: "Push delivered", value: (e) => hiddenNum(e.pushed) },
    { label: "Opened from it", value: (e) => hiddenNum(e.opened_from_notice) },
    { label: "Tickets tapped", value: (e) => hiddenNum(e.ticket_tappers) },
    { label: "Website tapped", value: (e) => hiddenNum(e.website_tappers) },
  ], x.events, "No events at this venue on Mantelier yet.");

  const recent = x.seen_monthly.slice(-6).reverse();
  table($("basic-seen"), [
    { label: "Month", value: (m) => monthLabel(m, true) },
    { label: "Saw you in a list", value: (m) => hiddenNum(m.seen_by) },
    { label: "Opened your page", value: (m) => hiddenNum(m.opened_by) },
    // Only when both are real numbers: a share of a hidden count would
    // give the hidden count away.
    { label: "Opened", value: (m) => m.seen_by && m.opened_by ? `${Math.round((100 * m.opened_by) / m.seen_by)}%` : "–" },
  ], recent, "Nothing seen yet.");

  if (x.trips.added_12m == null && x.trips.upcoming == null) {
    empty($("basic-trips"), "Fewer than 5 members so far.");
  } else {
    renderBars($("basic-trips"), [
      { label: "Added you to a trip, last 12 months", value: x.trips.added_12m },
      { label: "Planning a visit still to come", value: x.trips.upcoming },
    ]);
  }
}

const sourceNames = {
  explore: "Explore", search: "Search", map: "Map", guides: "Guides", rankings: "Rankings",
  events: "Events", passport: "Their Passport", wishlist: "Their wishlist", trips: "Their trips",
  friends: "A friend", community: "Community", news: "News", notifications: "A notification",
  push: "A push", venue: "Another venue's page", event: "An event", private_chefs: "Private chefs",
  stays: "Their stays", unknown: "Not recorded (older app)",
};
const surfaceNames = {
  explore: "Explore", search: "Search results", map: "Map", guides: "Guides", rankings: "Rankings",
  events: "Events", wishlist: "Wishlists", community: "Community", private_chefs: "Private chefs",
};
const dimensionNames = {
  cuisine_family: "cuisine", city: "city", country: "country", search_type: "type",
  restaurant_award: "award", hotel_keys: "Keys",
};
const filterValueNames = {
  restaurants: "Restaurants", hotels: "Hotels", events: "Events",
  oneStar: "1 Star", twoStars: "2 Stars", threeStars: "3 Stars", worlds50Best: "World's 50 Best", hallOfFame: "Hall of Fame",
  oneKey: "1 Key", twoKeys: "2 Keys", threeKeys: "3 Keys",
};
function signalLabel(x) {
  const name = x.dimension === "country" ? countryLabel(x.value) : filterValueNames[x.value] ?? x.label ?? x.value;
  return `${name} (${dimensionNames[x.dimension] ?? x.dimension})`;
}

const scoreNames = {
  overall: "Overall", food: "Food", service: "Service", wine: "Wine", atmosphere: "Atmosphere",
  room: "Room", experience: "Experience", value: "Value",
};

// Highest average first, so high and low read straight off the table.
// Overall sits on top: it is the average of the others, not a subject.
function renderProScores(s) {
  const fillText = (x, side) => {
    if (x.fill === "counted") return num(x[side]);
    if (x.fill === "most") return side === "filled" ? "Most" : "fewer than 5";
    if (x.fill === "few") return side === "filled" ? "fewer than 5" : "Most";
    return "fewer than 5";
  };
  const subjects = s.scores
    .filter((x) => x.key !== "overall" && x.average != null)
    .sort((a, b) => b.average - a.average);
  const rows = [
    ...s.scores.filter((x) => x.key === "overall"),
    ...subjects,
    ...s.scores.filter((x) => x.key !== "overall" && x.average == null),
  ];
  const high = subjects[0];
  const low = subjects[subjects.length - 1];
  $("pro-scores-sub").textContent = s.members == null
    ? "Each member once, on their latest visit. Shown from 5 members."
    : subjects.length > 1
      ? `${num(s.members)} members, each once, on their latest visit. Highest: ${scoreNames[high.key]} ${high.average.toFixed(1)}. Lowest: ${scoreNames[low.key]} ${low.average.toFixed(1)}.`
      : `${num(s.members)} members, each once, on their latest visit.`;
  table($("pro-scores"), [
    { label: "Score", value: (x) => scoreNames[x.key] ?? x.key },
    { label: "Average", value: (x) => x.average == null ? "fewer than 5" : `${x.average.toFixed(1)} / 10` },
    { label: "Filled in", value: (x) => fillText(x, "filled") },
    { label: "Left blank", value: (x) => fillText(x, "blank") },
  ], rows, "Fewer than 5 members have recorded a visit yet.");
}

function renderProInsights(x, search) {
  renderBars($("pro-sources"), x.sources.map((s) => ({ label: sourceNames[s.source] ?? s.source, value: s.people })),
    "No page visits in the last 90 days.", { share: true });
  renderBars($("pro-surfaces"), x.seen_surfaces.map((s) => ({ label: surfaceNames[s.surface] ?? s.surface, value: s.people })),
    "Not seen in a list in the last 90 days.");

  renderBars($("pro-from-news"), x.from_news.map((n) => ({ label: n.title, value: n.people })),
    "No visits from news articles yet.");
  renderBars($("pro-from-events"), x.from_events.map((e) => ({ label: e.name, value: e.people })),
    "No visits from event pages yet.");

  table($("pro-event-depth"), [
    { label: "Event", value: eventCell },
    { label: "Said Going", value: (e) => hiddenNum(e.went_going) },
    { label: "A friend already going", value: (e) => hiddenNum(e.going_with_friend) },
    { label: "Changed their mind", value: (e) => hiddenNum(e.changed_mind) },
    { label: "Decided ahead", value: (e) => e.median_lead_days == null ? "–" : `${num(e.median_lead_days)} days` },
  ], x.events, "No events at this venue on Mantelier yet.");

  if (!x.photos.length) {
    empty($("pro-photos"), "No published photos yet.");
  } else {
    renderBars($("pro-photos"), x.photos.map((ph, i) => ({
      label: i === 0 ? "Photo 1 (cover)" : `Photo ${i + 1}`, value: ph.viewers,
    })), undefined, { top: 12 });
  }

  $("pro-searches-sub").textContent = x.searched_by_name == null
    ? "Cuisines, cities and countries that searches named, last 90 days. Never the typed text."
    : `${num(x.searched_by_name)} members searched for you by name in the last 90 days. Below: cuisines, cities and countries that searches named. Never the typed text.`;
  renderBars($("pro-searches"), search.matches.map((m) => ({ label: signalLabel(m), value: m.people })),
    "Not enough searches yet.");
  renderBars($("market-filters"), search.filters.map((m) => ({ label: signalLabel(m), value: m.people })),
    "Not enough searches yet.");
  renderBars($("market-no-results"), search.no_results.map((m) => ({ label: signalLabel(m), value: m.people })),
    search.no_results_people == null ? "Not enough searches yet." : `${num(search.no_results_people)} members, with no filter or name in their search.`);
}

function renderPro(r, m, insights, search) {
  const p = r.pro;
  renderBars($("pro-country"), p.audience_country.map((x) => ({ label: countryLabel(x.country), value: x.people })),
    "No audience yet.", { share: true });
  renderBars($("pro-age"),
    [...p.audience_age]
      .sort((a, b) => ageOrder.indexOf(a.age) - ageOrder.indexOf(b.age))
      .map((x) => ({ label: x.age === "none" ? "Not given" : x.age, value: x.people })),
    "No audience yet.", { share: true, top: 10 });

  const bm = p.benchmark;
  $("pro-bench-sub").textContent = bm.group === "city"
    ? `Visitors in the last 90 days, next to ${num(bm.peers)} venues in the same city`
    : `Visitors in the last 90 days, next to ${num(bm.peers)} venues in the same country with the same stars`;
  if (bm.median == null) {
    empty($("pro-bench"), "Fewer than 5 similar venues to compare with.");
  } else {
    renderBars($("pro-bench"), [
      { label: "You", value: bm.you },
      { label: "Typical venue (median)", value: Math.round(bm.median) },
      { label: "Top quarter starts at", value: Math.round(bm.top_quarter) },
    ]);
  }
  renderColumns($("pro-trips"), p.trips, "city", monthLabel, { emptyText: "No trips to your city planned yet." });

  renderProInsights(insights, search);
  renderProScores(tierVenue.scores);

  renderBars($("market-cuisines"), m.cuisines.map((x) => ({ label: x.cuisine, value: x.people })),
    "Not enough interest yet.", { share: true });
  const typeNames = { dinner: "Dinner", lunch: "Lunch", festival: "Festival", gala: "Gala", tasting: "Tasting", brunch: "Brunch", party: "Party" };
  renderBars($("market-events"), [
    ...m.event_types.map((x) => ({ label: typeNames[x.type] ?? titleCase(x.type), value: x.people })),
    ...m.event_tags.map((x) => ({ label: `${x.tag} (tag)`, value: x.people })),
  ], "Not enough interest yet.", { top: 12 });
  matrix($("market-where"), m.venue_country, "member_country", "venue_country",
    (c) => countryLabel(c), (c) => countryLabel(c), "Members from", "Not enough interest yet.");
  matrix($("market-cuisine-country"), m.cuisine_country, "member_country", "cuisine",
    (c) => countryLabel(c), (c) => c, "Members from", "Not enough interest yet.", 6);
  renderBars($("market-destinations"), m.destinations.map((x) => ({ label: countryLabel(x.country), value: x.people })),
    "No upcoming trips yet.", { share: true });
  renderBars($("market-event-countries"), m.event_viewers.map((x) => ({ label: countryLabel(x.country), value: x.people })),
    "Not enough interest yet.", { share: true });
}

// A small table: rows by [rowKey], columns by [colKey] (the most common
// [maxCols]), cells shaded by size; hidden groups show "<5".
function matrix(target, cells, rowKey, colKey, rowLabel, colLabel, corner, emptyText, maxCols = 8) {
  const shown = cells.filter((c) => c.people != null);
  if (!shown.length) return empty(target, emptyText);
  const colTotals = {};
  for (const c of shown) colTotals[c[colKey]] = (colTotals[c[colKey]] ?? 0) + c.people;
  const cols = Object.keys(colTotals).sort((a, b) => colTotals[b] - colTotals[a]).slice(0, maxCols);
  const rowTotals = {};
  for (const c of shown) rowTotals[c[rowKey]] = (rowTotals[c[rowKey]] ?? 0) + c.people;
  const rows = Object.keys(rowTotals).sort((a, b) => rowTotals[b] - rowTotals[a]);
  const max = Math.max(...shown.map((c) => c.people));
  const lookup = {};
  for (const c of cells) lookup[`${c[rowKey]}|${c[colKey]}`] = c;
  const head = el("tr", {}, el("th", { text: corner }), ...cols.map((c) => el("th", { text: colLabel(c) })));
  const body = rows.map((rk) =>
    el("tr", {}, el("td", { text: rowLabel(rk) }), ...cols.map((ck) => {
      const c = lookup[`${rk}|${ck}`];
      if (!c) return el("td", { class: "zero", text: "–" });
      if (c.people == null) return el("td", { class: "zero", text: "<5" });
      const td = el("td", { class: "heat", text: num(c.people) });
      td.style.background = `rgba(35, 71, 61, ${0.06 + 0.36 * (c.people / max)})`;
      return td;
    })),
  );
  target.replaceChildren(el("table", {}, el("thead", {}, head), el("tbody", {}, ...body)));
}

// ---- example data (fictional, deterministic)

function exampleMonths(base, growth, wobble) {
  const now = new Date();
  return Array.from({ length: 12 }, (_, i) => {
    const d = new Date(now.getFullYear(), now.getMonth() - 11 + i, 1);
    const month = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}`;
    const seasonal = 1 + 0.18 * Math.sin((d.getMonth() / 12) * Math.PI * 2 + 1.2);
    const val = (b) => Math.round(b * (1 + growth * i) * seasonal * (1 + wobble * Math.sin(i * 2.3)));
    return {
      month,
      visitors: val(base),
      opens: val(base * 1.6),
      tappers: val(base * 0.34),
      new_followers: val(base * 0.12),
      new_saves: val(base * 0.09),
    };
  });
}

function exampleReport() {
  const now = new Date();
  const ahead = (n) => {
    const d = new Date(now.getFullYear(), now.getMonth() + n, 1);
    return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}`;
  };
  const inDays = (n) => new Date(now.getTime() + n * 86400000).toISOString().slice(0, 10);
  return {
    venue: { type: "restaurant", name: "Example Restaurant", city: "Amsterdam", country: "NL", stars: 2, cuisine: "Modern Cuisine" },
    basic: {
      monthly: exampleMonths(210, 0.045, 0.08),
      taps: [
        { destination: "booking", people: 486 },
        { destination: "website", people: 312 },
        { destination: "directions", people: 174 },
        { destination: "phone", people: 61 },
      ],
      totals: { visitors_12m: 2640, followers: 918, saves: 604, visits: 237, tappers_12m: 897, rating: 4.6, raters: 141 },
      events: [
        { name: "Four Hands with a guest chef", start_date: inDays(24), city: "Amsterdam", viewers: 1240, interested: 212, going: 64, attended: null },
        { name: "Winemaker dinner", start_date: inDays(-38), city: "Amsterdam", viewers: 860, interested: 140, going: 48, attended: 41 },
        { name: "Game season lunch", start_date: inDays(-96), city: "Amsterdam", viewers: 530, interested: 77, going: 29, attended: 26 },
      ],
    },
    pro: {
      audience_country: [
        { country: "NL", people: 1380 }, { country: "BE", people: 412 }, { country: "DE", people: 305 },
        { country: "GB", people: 188 }, { country: "FR", people: 121 }, { country: "US", people: 74 },
        { country: "none", people: 160 },
      ],
      audience_age: [
        { age: "16-24", people: 96 }, { age: "25-34", people: 612 }, { age: "35-44", people: 788 },
        { age: "45-54", people: 541 }, { age: "55-64", people: 302 }, { age: "65+", people: 118 },
        { age: "none", people: 183 },
      ],
      trips: [0, 1, 2, 3, 4, 5].map((n) => ({
        month: ahead(n),
        city: [148, 172, 131, 205, 244, 196][n],
        country: [410, 455, 388, 520, 610, 498][n],
      })),
      benchmark: { group: "city", peers: 38, you: 690, median: 270, top_quarter: 520 },
    },
  };
}

function exampleMarket() {
  return {
    cuisines: [
      ["Modern Cuisine", 3120], ["Creative", 2480], ["Japanese", 1760], ["French", 1540],
      ["Seafood", 1210], ["Italian", 1080], ["Farm to table", 930], ["Nordic", 640],
    ].map(([cuisine, people]) => ({ cuisine, people })),
    event_types: [
      ["dinner", 2210], ["festival", 1340], ["tasting", 860], ["lunch", 540], ["gala", 310],
    ].map(([type, people]) => ({ type, people })),
    event_tags: [["Four Hands", 1480], ["Guest Chef", 1290], ["Winemaker", 940]].map(([tag, people]) => ({ tag, people })),
    venue_country: [
      ["NL", "NL", 2410], ["NL", "BE", 980], ["NL", "FR", 760], ["NL", "DE", 410], ["NL", "IT", 520], ["NL", "DK", 230],
      ["BE", "BE", 1120], ["BE", "NL", 640], ["BE", "FR", 590], ["BE", "IT", 210],
      ["DE", "DE", 890], ["DE", "NL", 330], ["DE", "FR", 240], ["DE", "IT", 260],
      ["GB", "FR", 280], ["GB", "NL", 190], ["GB", "DK", 140], ["GB", "ES", 120],
    ].map(([member_country, venue_country, people]) => ({ member_country, venue_country, people })),
    cuisine_country: [
      ["NL", "Modern Cuisine", 1420], ["NL", "Creative", 1180], ["NL", "Japanese", 860], ["NL", "French", 610], ["NL", "Seafood", 540], ["NL", "Nordic", 300],
      ["BE", "Modern Cuisine", 690], ["BE", "French", 640], ["BE", "Creative", 520], ["BE", "Seafood", 330], ["BE", "Japanese", 210],
      ["DE", "Modern Cuisine", 540], ["DE", "Creative", 410], ["DE", "Italian", 380], ["DE", "Japanese", 270],
      ["GB", "Creative", 220], ["GB", "French", 190], ["GB", "Nordic", 150], ["GB", "Japanese", 140],
    ].map(([member_country, cuisine, people]) => ({ member_country, cuisine, people })),
    destinations: [["FR", 820], ["IT", 760], ["ES", 540], ["BE", 470], ["DK", 330], ["NL", 300], ["JP", 140]]
      .map(([country, people]) => ({ country, people })),
    event_viewers: [["NL", 3010], ["BE", 1420], ["FR", 1180], ["IT", 920], ["DE", 610], ["ES", 480]]
      .map(([country, people]) => ({ country, people })),
  };
}

// The insights added on 2 November 2026, for the example venue.
function exampleScores() {
  const row = (key, average, filled, blank) => ({ key, average, filled, blank, fill: "counted" });
  return {
    members: 141,
    scores: [
      row("overall", 8.4, 128, 13),
      row("food", 9.1, 126, 15),
      row("service", 8.6, 119, 22),
      row("wine", 8.2, 74, 67),
      row("atmosphere", 7.9, 98, 43),
      row("value", 7.2, 88, 53),
    ],
  };
}

function exampleInsights() {
  const inDays = (n) => new Date(Date.now() + n * 86400000).toISOString().slice(0, 10);
  const months = exampleMonths(210, 0.045, 0.08);
  return {
    tracking_since: "2026-11-02",
    sources: [
      ["search", 690], ["guides", 410], ["map", 352], ["explore", 318], ["friends", 204],
      ["event", 151], ["push", 88], ["rankings", 64],
    ].map(([source, people]) => ({ source, people })),
    seen_monthly: months.map((m) => ({ month: m.month, seen_by: Math.round(m.visitors * 4.2), opened_by: m.visitors })),
    seen_surfaces: [
      ["search", 1840], ["explore", 1510], ["guides", 980], ["map", 610], ["rankings", 330], ["wishlist", 120],
    ].map(([surface, people]) => ({ surface, people })),
    searched_by_name: 312,
    from_news: [
      { title: "Ten tables worth the trip this winter", people: 214 },
      { title: "The chefs cooking four hands this season", people: 96 },
    ],
    from_events: [
      { name: "Four Hands with a guest chef", people: 182 },
      { name: "Winemaker dinner", people: 77 },
      { name: "A festival elsewhere, with you as a guest", people: 41 },
    ],
    photos: [1460, 820, 610, 540, 205].map((viewers) => ({ viewers })),
    trips: { added_12m: 164, upcoming: 58 },
    events: [
      { name: "Four Hands with a guest chef", start_date: inDays(24), notified: 918, pushed: 640, opened_from_notice: 286,
        ticket_tappers: 171, website_tappers: 54, went_going: 64, going_with_friend: 23, changed_mind: 9, median_lead_days: 19 },
      { name: "Winemaker dinner", start_date: inDays(-38), notified: 870, pushed: 602, opened_from_notice: 241,
        ticket_tappers: 122, website_tappers: 38, went_going: 48, going_with_friend: 17, changed_mind: 6, median_lead_days: 12 },
      { name: "Game season lunch", start_date: inDays(-96), notified: 790, pushed: 551, opened_from_notice: 163,
        ticket_tappers: 70, website_tappers: null, went_going: 29, going_with_friend: 8, changed_mind: null, median_lead_days: 9 },
    ],
  };
}

function exampleSearch() {
  const rows = (signal, list) => list.map(([dimension, value, label, people]) => ({ signal, dimension, value, label, people }));
  return {
    tracking_since: "2026-11-02",
    searchers: 2860,
    no_results_people: 74,
    matches: rows("search_match", [
      ["city", "c1", "Amsterdam", 1840], ["cuisine_family", "japanese", "Japanese", 1210],
      ["city", "c2", "Antwerp", 720], ["cuisine_family", "seafood", "Fish & seafood", 650],
      ["country", "DK", "Denmark", 410], ["city", "c3", "Copenhagen", 380],
    ]),
    filters: rows("filter", [
      ["search_type", "restaurants", "restaurants", 1630], ["country", "NL", "Netherlands", 1210],
      ["restaurant_award", "twoStars", "twoStars", 690], ["cuisine_family", "french", "French", 540],
      ["country", "BE", "Belgium", 470], ["hotel_keys", "threeKeys", "threeKeys", 210],
    ]),
    no_results: rows("no_results", [
      ["cuisine_family", "korean", "Korean", 96], ["city", "c4", "Utrecht", 61],
      ["restaurant_award", "threeStars", "threeStars", 44], ["country", "PT", "Portugal", 31],
    ]),
  };
}

supabase.auth.onAuthStateChange((event) => {
  if (event === "SIGNED_OUT") show("login");
});

route();
