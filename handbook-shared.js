// Child dose rules, shared by the build (static table) and the page (calculator).
// lo/hi: mg per kg per dose. max: largest single dose in mg. ml: mg per ml of the usual syrup.
var CD = [
  { n: "Paracetamol", ref: "Paracetamol", lo: 10, hi: 15, max: 1000, ml: 24, str: "syrup 120 mg / 5 ml", how: "Every 6 h, max 4 times a day", long: "While fever or pain", minM: 0, note: "Safe in dengue." },
  { n: "Ibuprofen", ref: "Ibuprofen", lo: 5, hi: 10, max: 400, ml: 20, str: "syrup 100 mg / 5 ml", how: "Every 8 h with food", long: "2–3 days", minM: 3, note: "Never in dengue, dehydration or a bad asthma attack." },
  { n: "Amoxicillin (pneumonia)", ref: "Amoxicillin", hi: 40, max: 1000, ml: 50, str: "syrup 250 mg / 5 ml", how: "Twice a day", long: "5 days", minM: 2, note: "Fast breathing or chest indrawing without danger signs (WHO)." },
  { n: "Azithromycin", ref: "Azithromycin", hi: 10, max: 500, ml: 40, str: "syrup 200 mg / 5 ml", how: "Once a day", long: "3 days", minM: 6, note: "" },
  { n: "Prednisolone (asthma)", ref: "Prednisolone", lo: 1, hi: 2, max: 40, tab: 5, str: "5 mg tablets", how: "Once a day, morning, with food", long: "3–5 days", minM: 12, note: "" },
  { n: "ORS (some dehydration, Plan B)", ref: "Oral rehydration", kind: "ors", how: "Small sips, over 4 hours", long: "Then after each loose stool", minM: 0, note: "Under 2 y: 50–100 ml after each stool; 2–10 y: 100–200 ml." },
  { n: "Zinc", ref: "Zinc", kind: "zinc", how: "Once a day", long: "10–14 days", minM: 0, note: "With ORS for every child with diarrhoea." },
  { n: "Artesunate + mefloquine (ASMQ)", ref: "Artesunate + mefloquine", kind: "asmq", how: "Once a day", long: "3 days", minM: 0, note: "Test first. Check the CNM weight chart on the box." },
  { n: "Primaquine (P. falciparum, single low dose)", ref: "Primaquine", hi: 0.25, max: 15, str: "", how: "Once, with the ACT", long: "1 dose", minM: 6, note: "Not under 6 months or in pregnancy." },
  { n: "Albendazole", ref: "Albendazole", kind: "alb", how: "One dose", long: "Repeat every 6 months", minM: 12, note: "Not under 1 year." },
  { n: "Artesunate injection (severe malaria)", ref: "Artesunate injection", kind: "art", how: "At 0, 12, 24 h, then daily", long: "Until able to swallow, then 3-day ACT", minM: 0, note: "Hospital. Refer fast.", hosp: 1 },
  { n: "Ceftriaxone", ref: "Ceftriaxone", lo: 50, hi: 80, max: 2000, how: "Once a day IV/IM", long: "As advised", minM: 1, note: "Meningitis 100 mg/kg/day. Hospital.", hosp: 1 },
  { n: "Gentamicin", ref: "Gentamicin", lo: 5, hi: 7.5, how: "Once a day IV/IM", long: "As advised", minM: 0, note: "Newborn 5 mg/kg. Hospital.", hosp: 1 }
];
// Round to a measurable amount; the top of a range rounds down, the bottom rounds up, so the dose stays inside the rule.
function cdR(x, up) { var e = 1e-9, f = up ? Math.ceil : Math.floor, s = x >= 20 ? 5 : 0.5; var r = f(x / s - (up ? e : -e)) * s; return r > 0 ? r : s; }
function cdMl(x, up) { var f = up ? Math.ceil : Math.floor, r = f(x * 2 + (up ? -1e-9 : 1e-9)) / 2; return r > 0 ? r : 0.5; }
function cdNum(x) { return String(x).replace(/\.0$/, ""); }
// Returns { dose: "75 mg", amt: "3 ml of syrup 120 mg / 5 ml", warn: "" } for weight w (kg) and age in months a (or null).
function cdose(r, w, a) {
  var o = { dose: "", amt: "", warn: "" };
  if (a != null && a < r.minM) { o.warn = "Not for this age"; return o; }
  if (r.kind === "ors") { o.dose = cdNum(Math.round(w * 75 / 10) * 10) + " ml"; o.amt = "in 4 hours (75 ml/kg)"; return o; }
  if (r.kind === "zinc") { if (a == null) { o.dose = "10 mg (under 6 months) or 20 mg"; return o; } o.dose = a < 6 ? "10 mg" : "20 mg"; o.amt = a < 6 ? "½ tablet of 20 mg" : "1 tablet of 20 mg"; return o; }
  if (r.kind === "alb") { if (a == null) { o.dose = "1–2 y: 200 mg · 2 y+: 400 mg"; return o; } o.dose = a < 24 ? "200 mg" : "400 mg"; o.amt = a < 24 ? "½ tablet of 400 mg" : "1 tablet of 400 mg"; return o; }
  if (r.kind === "asmq") {
    if (w < 5) { o.warn = "Under 5 kg: refer"; return o; }
    o.dose = w < 9 ? "1 tablet 25/55 mg" : w < 18 ? "2 tablets 25/55 mg" : w < 30 ? "1 tablet 100/220 mg" : "2 tablets 100/220 mg"; o.amt = "each day for 3 days"; return o;
  }
  if (r.kind === "art") { var k = w < 20 ? 3 : 2.4; o.dose = cdNum(Math.round(w * k * 10) / 10) + " mg"; o.amt = k + " mg/kg"; return o; }
  var mx = r.max || 1e9, hi = Math.min(w * r.hi, mx), lo = r.lo ? Math.min(w * r.lo, mx) : null;
  o.dose = (lo != null && cdR(lo, 1) < cdR(hi) ? cdNum(cdR(lo, 1)) + "–" : "") + cdNum(cdR(hi)) + " mg";
  if (r.ml) o.amt = (lo != null && cdMl(lo / r.ml, 1) < cdMl(hi / r.ml) ? cdNum(cdMl(lo / r.ml, 1)) + "–" : "") + cdNum(cdMl(hi / r.ml)) + " ml of " + r.str;
  else if (r.tab) { var tl = lo != null ? Math.ceil(lo / r.tab * 2 - 1e-9) / 2 : null, th = Math.floor(hi / r.tab * 2 + 1e-9) / 2; o.amt = (tl != null && tl < th ? cdNum(tl) + "–" : "") + cdNum(th) + " × " + r.str; o.dose = (tl != null && tl < th ? cdNum(tl * r.tab) + "–" : "") + cdNum(th * r.tab) + " mg"; }
  if (r.max && w * r.hi > r.max) o.warn = "Adult maximum reached";
  return o;
}
function cdRule(r) {
  if (r.kind === "ors") return "75 ml/kg over 4 h";
  if (r.kind === "zinc") return "Under 6 months 10 mg; 6 months+ 20 mg";
  if (r.kind === "alb") return "1–2 years 200 mg; 2 years+ 400 mg, single";
  if (r.kind === "asmq") return "5–8 kg 1 tab 25/55 · 9–17 kg 2 tabs 25/55 · 18–29 kg 1 tab 100/220 · 30 kg+ 2 tabs 100/220";
  if (r.kind === "art") return "Under 20 kg 3 mg/kg; 20 kg+ 2.4 mg/kg";
  return (r.lo ? r.lo + "–" : "") + r.hi + " mg/kg per dose" + (r.max ? " (max " + r.max + " mg)" : "");
}
