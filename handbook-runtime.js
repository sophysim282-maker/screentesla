// Interactive parts of the handbook: child dose calculator, mixing check, patient slip.
// Runs in the built page; needs handbook-shared.js (CD, cdose) before it.
{
const $ = id => document.getElementById(id);
const esc = s => String(s).replace(/[&<>"]/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
const cardHref = n => { const c = [...document.querySelectorAll(".d")].find(d => d.querySelector("h3").textContent.startsWith(n)); return c ? "#" + c.id : null; };

// Child dose calculator
const cw = $("cw"), ca = $("ca"), cu = $("cu"), out = $("cout");
const calc = () => {
  const w = parseFloat(cw.value), av = parseFloat(ca.value);
  const a = isNaN(av) ? null : (cu.value === "y" ? av * 12 : av);
  if (!(w > 0)) { out.innerHTML = '<p class="hint">Type the weight to see the doses.</p>'; return; }
  let warn = "";
  if (a != null && a < 2) warn = '<div class="cwarn"><b>Young baby under 2 months:</b> check danger signs (not feeding, fits, fast breathing, fever or cold, yellow) and refer. Do not treat at home.</div>';
  else if (w < 3 || w > 80) warn = '<div class="cwarn">Check the weight: ' + esc(w) + ' kg looks wrong.</div>';
  if (a == null) warn += '<div class="cnote">Add the age for zinc, albendazole and age limits.</div>';
  const rows = CD.map(r => {
    const o = cdose(r, w, a), h = cardHref(r.ref);
    const nm = h ? '<a href="' + h + '">' + esc(r.n) + "</a>" : esc(r.n);
    if (o.warn && !o.dose) return '<tr class="na"><td data-l="Medicine">' + nm + '</td><td data-l="Dose" colspan="2"><i>' + esc(o.warn) + "</i></td><td data-l=\"How\"></td></tr>";
    return "<tr" + (r.hosp ? ' class="hosp"' : "") + '><td data-l="Medicine">' + nm + (r.hosp ? "<small>Hospital</small>" : "") + '</td><td data-l="Dose each time"><b class="cdv">' + esc(o.dose) + "</b>" + (o.warn ? '<small class="wt">' + esc(o.warn) + "</small>" : "") + '</td><td data-l="Give">' + esc(o.amt) + '</td><td data-l="How">' + esc(r.how) + "<small>" + esc(r.long) + (r.note ? " · " + esc(r.note) : "") + "</small></td></tr>";
  }).join("");
  out.innerHTML = warn + '<div class="scroll"><table class="stack cres"><thead><tr><th>Medicine</th><th>Dose each time</th><th>Give</th><th>How often · how long</th></tr></thead><tbody>' + rows + "</tbody></table></div>";
};
[cw, ca, cu].forEach(e => e.addEventListener("input", calc));

// Mixing check
const sel = $("mxsel"), chipsEl = $("mxchips"), res = $("mxres"), rowsAll = [...document.querySelectorAll("#mxt tr")];
let picked = [];
const keyOf = n => n.toLowerCase().startsWith("alcohol") ? "alcohol" : n.toLowerCase();
const hit = (keys, n) => keys.split("|").some(k => n.startsWith(k));
const mix = () => {
  chipsEl.innerHTML = picked.map((n, i) => '<button type="button" data-i="' + i + '">' + esc(n) + " ✕</button>").join("");
  if (!picked.length) { res.innerHTML = ""; return; }
  const ks = picked.map(keyOf), found = [], watch = [];
  rowsAll.forEach(tr => {
    const A = tr.dataset.a, B = tr.dataset.b;
    const ia = ks.findIndex(k => hit(A, k)), ib = ks.findIndex((k, j) => hit(B, k) && (j !== ia || A === B));
    if (ia > -1 && ib > -1 && ia !== ib) found.push(tr);
    else if (ia > -1 || ib > -1) watch.push(tr);
  });
  const tbl = list => '<div class="scroll"><table class="stack mxt"><thead><tr><th>This</th><th>+ this</th><th>What happens</th><th>What to do</th></tr></thead><tbody>' + list.map(t => t.outerHTML).join("") + "</tbody></table></div>";
  res.innerHTML = (found.length ? '<div class="mxbad"><b>⚠ ' + found.length + " dangerous mix" + (found.length > 1 ? "es" : "") + " found</b></div>" + tbl(found)
    : picked.length > 1 ? '<div class="mxok">✓ No dangerous mix in this book for these medicines. Still check the leaflet.</div>' : '<div class="mxok">Add one more medicine to check the mix.</div>')
    + (watch.length ? '<details class="mxw"><summary>Also watch with other medicines (' + watch.length + ")</summary>" + tbl(watch) + "</details>" : "");
};
sel.addEventListener("change", () => { if (sel.value && !picked.includes(sel.value)) picked.push(sel.value); sel.value = ""; mix(); });
chipsEl.addEventListener("click", e => { const b = e.target.closest("button"); if (b) { picked.splice(+b.dataset.i, 1); mix(); } });
$("mxclr").addEventListener("click", () => { picked = []; mix(); });

// Patient slip
const blank = $("slipblank").querySelector(".pslip");
const sm = id => $("sm-" + id), outS = sm("out");
const fill = () => {
  const c = sm("med").value ? $(sm("med").value) : null;
  if (!c) { outS.innerHTML = ""; return; }
  const s = blank.cloneNode(true);
  s.querySelector(".ps-med .ps-v").textContent = c.querySelector("h3").textContent;
  s.querySelector(".ps-med").insertAdjacentHTML("afterbegin", '<span class="ps-pic">' + c.querySelector(".form .pic").innerHTML + "</span>");
  s.querySelectorAll(".ps-r")[2].querySelector(".ps-v").textContent = sm("amt").value;
  s.querySelectorAll(".ps-t span").forEach((t, i) => { const on = sm("t" + i).checked; t.classList.toggle("on", on); t.querySelector("em").textContent = on ? "✓" : ""; });
  const twos = s.querySelectorAll(".ps-2 .ps-v");
  twos[0].textContent = sm("days").value ? sm("days").value + " days · " + sm("days").value + " ថ្ងៃ" : "";
  twos[1].textContent = sm("food").checked ? "✓ Yes · បាទ/ចាស" : "Not needed";
  s.querySelector(".ps-back .ps-v").textContent = sm("back").value;
  outS.innerHTML = '<h3 class="h3s">Preview</h3>'; outS.appendChild(s);
};
sm("med").addEventListener("change", () => {
  const c = sm("med").value ? $(sm("med").value) : null;
  if (c) {
    c.querySelectorAll(".sl").forEach((t, i) => sm("t" + i).checked = t.classList.contains("on"));
    const ch = [...c.querySelectorAll(".chips2 span")].map(x => x.textContent);
    const d = ch.map(t => t.match(/For (\d+)/)).find(Boolean);
    sm("days").value = d ? d[1] : "";
    sm("food").checked = ch.some(t => /With food/.test(t));
    sm("amt").value = "";
  }
  fill();
});
["amt", "days", "back", "t0", "t1", "t2", "t3", "food"].forEach(k => sm(k).addEventListener("input", fill));
sm("print").addEventListener("click", () => {
  if (!outS.querySelector(".pslip")) { sm("med").focus(); return; }
  document.body.classList.add("printslip"); window.print();
  setTimeout(() => document.body.classList.remove("printslip"), 500);
});
}
