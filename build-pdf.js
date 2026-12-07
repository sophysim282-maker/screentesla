// Builds cambodia-medicines.pdf from cambodia-medicines.html.
// Adds a clickable contents page and an A–Z medicine index; every link inside
// the handbook (symptoms, steps, medicine names, sources) jumps within the PDF.
const { chromium } = require('playwright');
const path = require('path');

const IN = path.join(__dirname, 'cambodia-medicines.html');
const OUT = path.join(__dirname, 'cambodia-medicines.pdf');

const PRINT_CSS = `
@page{size:A4;margin:12mm 11mm 15mm}
html{-webkit-print-color-adjust:exact;print-color-adjust:exact}
:root,:root[data-theme]{color-scheme:light!important}
body{background:#fff!important}
.tabs,.totop,#q,#count,.jsonly,.mnav,.links,#practice,.howto,.find{display:none!important}
.book{display:block!important}main{border:0!important;padding:0!important}
.top{padding:0 0 14px!important;border-bottom:4px solid #0b8a54}
.sec{margin:0!important;padding-top:4px;break-before:page}
.grp{break-before:page;margin-bottom:0!important}
#g-pain{break-before:auto}
.d,.lc,.sgc,.pc,.ty,.tile,.st,.refs li,tr,.step,.tlbox,.lc header{break-inside:avoid}
.gh,h2,h3,.up,.lab{break-after:avoid}
.entries{grid-template-columns:1fr!important;row-gap:14px!important}
.pans{grid-template-columns:1.1fr 1fr 1.1fr!important}.p3{grid-column:auto!important}
.act{flex-direction:column!important;text-align:center!important;align-items:center!important}
.d{box-shadow:none!important;padding:14px 16px!important}
.sec{margin-bottom:0!important}
a{color:inherit}
.back{display:inline-flex;align-items:center;gap:4px;font:600 12px "Kantumruy Pro",sans-serif;color:#0b8a54!important;text-decoration:none;border:1.5px solid #0b8a54;border-radius:999px;padding:2px 10px;margin:0 0 8px}
.gh .back{color:#fff!important;border-color:#fff;margin:0 0 0 auto;align-self:flex-start}
#toc{break-after:page}
#toc h2,#az h2{font-size:28px;margin:8px 0 4px}
#toc .note,#az .note{color:#5b6661;margin:0 0 14px;font-size:14px}
.tcols{display:grid;grid-template-columns:1fr 1fr 1fr;gap:6px 20px}
.tblock{break-inside:avoid;margin-bottom:14px}
.tblock h3{font-size:16px;margin:0 0 6px;padding-bottom:4px;border-bottom:2px solid #0b8a54;color:#0b8a54}
.tl{display:flex;align-items:center;gap:8px;text-decoration:none;color:#1c2320!important;font-size:12.5px;padding:1.5px 0;border-bottom:1px dotted #d5d9d4}
.tl .dot{width:18px;height:18px;border-radius:50%;flex:none;display:grid;place-items:center;color:#fff;font-size:10px;font-weight:700}
.tl .sp2{width:22px;height:22px;flex:none}.tl .sp2 svg{width:100%;height:100%}
.tl .pg{margin-left:auto;color:#0b8a54;font-weight:700}
#az{break-before:page}
.azl{columns:3;column-gap:22px;font-size:12.5px}
.azl a{display:block;text-decoration:none;color:#1c2320!important;padding:2px 0;break-inside:avoid;border-bottom:1px dotted #e2e4df}
.azl a i{font-style:normal;display:inline-block;width:9px;height:9px;border-radius:50%;margin-right:6px}
.azl b{display:block;color:#0b8a54;font-size:15px;margin:6px 0 2px;break-after:avoid}
`;

(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ javaScriptEnabled: true });
  await p.goto('file://' + IN);
  await p.emulateMedia({ media: 'print', colorScheme: 'light' });
  await p.waitForTimeout(800);

  await p.evaluate((css) => {
    // Stop the page's own script from interfering, then add print styles.
    document.documentElement.classList.remove('js');
    const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);
    const esc = s => s.replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
    const link = (href, text, extra = '') => `<a class="tl" href="${href}">${extra}<span>${esc(text)}</span><span class="pg">›</span></a>`;

    // Give symptom cards ids so the contents can point at them.
    document.querySelectorAll('.sgc').forEach((c, i) => c.id = 'sym-' + i);

    const secs = [['start', 'How to use this book'], ['symptoms', 'Symptom pictures: what you see → what to give'], ['steps-tx', 'What first, what next: treatment steps'], ['body', 'Body map'], ['map', 'Picture map of medicine groups'], ['protocols', 'Quick protocols for Cambodia'], ['child-dose', 'Child dose table'], ['mixcheck', 'Dangerous medicine mixes'], ['slip', 'Patient slip (print & fill in)'], ['medicines', 'All medicines (by group)'], ['az', 'A–Z index of all medicines'], ['tricks', 'Name tricks'], ['danger', 'Danger list · Pregnancy & children'], ['fakes', 'Fake & misused medicines'], ['sources', 'Sources']];
    const groups = [...document.querySelectorAll('.grp')].map(g => [g.id, g.querySelector('.gh h2').textContent, getComputedStyle(g).getPropertyValue('--c').trim()]);
    const steps = [...document.querySelectorAll('.lc')].map(l => [l.id, l.querySelector('h3').textContent, l.querySelector('.pic').innerHTML]);
    const syms = [...document.querySelectorAll('.sgc')].map(c => [c.id, c.querySelector('b').textContent, c.querySelector('.sp').innerHTML]);

    const toc = document.createElement('section');
    toc.id = 'toc';
    toc.innerHTML = `<h2>Contents</h2><p class="note">This PDF is clickable: tap any line below, any symptom picture, any medicine name or any coloured “↑ Contents” button to jump.</p>
<div class="tcols">
<div><div class="tblock"><h3>Sections</h3>${secs.map(s => link('#' + s[0], s[1])).join('')}</div>
<div class="tblock"><h3>Medicine groups</h3>${groups.map((g, i) => link('#' + g[0], g[1], `<span class="dot" style="background:${g[2]}">${i + 1}</span>`)).join('')}</div></div>
<div><div class="tblock"><h3>Treatment steps: what first, what next</h3>${steps.map(s => link('#' + s[0], s[1], `<span class="sp2">${s[2]}</span>`)).join('')}</div></div>
<div><div class="tblock"><h3>Symptom pictures</h3>${syms.map(s => link('#' + s[0], s[1], `<span class="sp2">${s[2]}</span>`)).join('')}</div></div>
</div>`;
    const top = document.getElementById('top');
    top.after(toc);

    // A–Z medicine index.
    const meds = [...document.querySelectorAll('.d')].map(d => [d.id, d.querySelector('h3').textContent, getComputedStyle(d.closest('.grp')).getPropertyValue('--c').trim()])
      .sort((a, b) => a[1].localeCompare(b[1]));
    let last = '', html = '';
    meds.forEach(m => { const L = m[1][0].toUpperCase(); if (L !== last) { html += `<b>${L}</b>`; last = L; } html += `<a href="#${m[0]}"><i style="background:${m[2]}"></i>${esc(m[1])}</a>`; });
    const az = document.createElement('section');
    az.id = 'az'; az.className = 'sec';
    az.innerHTML = `<a class="back" href="#toc">↑ Contents</a><h2>A–Z index of all medicines</h2><p class="note">Tap a name to jump to it. The dot shows its group colour.</p><div class="azl">${html}</div>`;
    document.getElementById('tricks').before(az);

    // "↑ Contents" on every section and group header.
    document.querySelectorAll('main > .sec').forEach(s => { if (s.id !== 'az') s.insertAdjacentHTML('afterbegin', '<a class="back" href="#toc">↑ Contents</a>'); });
    document.querySelectorAll('.gh').forEach(h => h.insertAdjacentHTML('beforeend', '<a class="back" href="#toc">↑ Contents</a>'));

    // Show the flash-card answer and open any <details>.
    document.querySelectorAll('details').forEach(d => d.open = true);
  }, PRINT_CSS);
  await p.waitForTimeout(500);

  await p.pdf({
    path: OUT, format: 'A4', printBackground: true, scale: 0.82,
    outline: true, tagged: true, preferCSSPageSize: true,
    displayHeaderFooter: true,
    headerTemplate: '<span></span>',
    footerTemplate: '<div style="width:100%;font:9px sans-serif;color:#5b6661;padding:0 11mm;display:flex;justify-content:space-between"><span>Cambodia medicine handbook · Made by MED21MUTATION (COUCOU) · a memory aid, not a prescription</span><span>Page <span class="pageNumber"></span> of <span class="totalPages"></span></span></div>'
  });
  console.log('Wrote', OUT);
  await b.close();
})();
