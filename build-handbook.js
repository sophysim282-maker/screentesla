// Builds cambodia-medicines.html from cambodia-medicines-source.html.
// The output has every section written into the HTML, so it shows fully even
// in viewers that do not run JavaScript. A small script adds search and the
// flash-card "Next" button where JavaScript is available.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const SRC = path.join(__dirname, 'cambodia-medicines-source.html');
const OUT = path.join(__dirname, 'cambodia-medicines.html');
const EXTRA = ['handbook-shared.js', 'handbook-runtime.js'].map(f => fs.readFileSync(path.join(__dirname, f), 'utf8')).join('\n');

const RUNTIME = `{
document.documentElement.classList.add("js");
const $=id=>document.getElementById(id);
const cards=[...document.querySelectorAll(".d")],secs=[...document.querySelectorAll(".grp")],total=cards.length;
let grp="all";
const apply=()=>{const q=$("q").value.trim().toLowerCase();let n=0;
 cards.forEach(c=>c.classList.toggle("hide",!!q&&!c.dataset.s.includes(q)));
 secs.forEach(s=>{const vis=(grp==="all"||s.id==="g-"+grp)&&s.querySelector(".d:not(.hide)");s.classList.toggle("hide",!vis);if(vis)n+=s.querySelectorAll(".d:not(.hide)").length;});
 $("count").textContent=n+" of "+total+" medicines";$("empty").classList.toggle("hide",n>0);};
const setG=g=>{grp=g;document.querySelectorAll(".tab").forEach(t=>t.classList.toggle("on",t.dataset.g===g));
 const t=document.querySelector('.tlist:not(.m) .tab[data-g="'+g+'"]');if(t){$("gname").textContent=t.textContent;$("gic").innerHTML=t.querySelector(".ic").innerHTML;$("gic").style.background=t.querySelector(".ic").style.background||getComputedStyle(t).getPropertyValue("--c");}
 apply();const m=document.querySelector(".mnav");if(m)m.open=false;};
document.addEventListener("click",e=>{
 const a=e.target.closest("a[data-g]");if(a){setG(a.dataset.g);return;}
 const l=e.target.closest('a[href^="#m-"]');if(l){const c=document.querySelector(l.getAttribute("href"));if(c&&c.offsetParent===null){$("q").value="";setG("all");}}
});
$("q").addEventListener("input",apply);
$("q").addEventListener("keydown",e=>{if(e.key==="Enter")$("medicines").scrollIntoView({behavior:"smooth"});});
const nx=$("fn");if(nx)nx.addEventListener("click",()=>{const c=cards[Math.floor(Math.random()*cards.length)],g=c.closest(".grp"),
 col=getComputedStyle(g).getPropertyValue("--c");$("flash").style.setProperty("--c",col);
 $("fpic").innerHTML=c.querySelector(".form .pic").innerHTML;$("fname").textContent=c.querySelector("h3").textContent;
 $("fsub").textContent=c.querySelector(".form small").textContent+" · "+g.querySelector(".gh h2").textContent;
 $("fu").textContent=c.querySelector(".row.u span").textContent;$("fw").textContent=c.querySelector(".row.w span").textContent;
 $("fnote").textContent=c.querySelector(".note").textContent;$("fdet").open=false;});
}`;

(async () => {
  const b = await chromium.launch();
  const p = await b.newPage();
  const errs = [];
  p.on('pageerror', e => errs.push(e.message));
  await p.goto('file://' + SRC);
  await p.waitForTimeout(1200);
  if (errs.length) throw new Error('Source page errors: ' + errs.join('; '));

  const html = await p.evaluate(([runtime, extra]) => {
    const $ = id => document.getElementById(id);
    const toA = (el, href, cls) => {
      const a = document.createElement('a');
      a.className = cls; a.href = href; a.dataset.g = el.dataset.g;
      a.style.cssText = el.style.cssText; a.innerHTML = el.innerHTML;
      el.replaceWith(a); return a;
    };
    const href = g => g === 'all' ? '#medicines' : '#g-' + g;

    // Group tabs -> links; "All groups" starts selected.
    $('tabs').querySelectorAll('button.tab').forEach(t => {
      const a = toA(t, href(t.dataset.g), 'tab');
      if (a.dataset.g === 'all') a.classList.add('on');
    });
    // Phone menu: native <details>, opens without JavaScript.
    const det = document.createElement('details');
    det.className = 'mnav';
    det.innerHTML = '<summary class="gbtn" id="gbtn">' + $('gbtn').innerHTML + '</summary>';
    const ml = $('tabs').cloneNode(true);
    ml.id = 'tabs-m'; ml.className = 'tlist m';
    det.appendChild(ml);
    $('gbtn').replaceWith(det);

    // Picture-map tiles, body-map list and markers -> links.
    document.querySelectorAll('button.tile').forEach(t => toA(t, href(t.dataset.g), 'tile'));
    document.querySelectorAll('.bl button').forEach(t => toA(t, href(t.dataset.g), ''));
    document.querySelectorAll('g.bm').forEach(g => {
      const a = document.createElementNS('http://www.w3.org/2000/svg', 'a');
      a.setAttribute('href', href(g.dataset.g));
      a.setAttribute('aria-label', g.getAttribute('aria-label'));
      g.removeAttribute('tabindex'); g.removeAttribute('role'); g.removeAttribute('aria-label');
      g.replaceWith(a); a.appendChild(g);
    });

    // Flash card: answer behind a native "Show answer" toggle.
    const c = document.querySelector('.d'), grp = c.closest('.grp');
    const fl = $('flash');
    fl.style.setProperty('--c', getComputedStyle(grp).getPropertyValue('--c'));
    const t = s => s.replace(/[&<>"]/g, ch => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[ch]));
    fl.innerHTML = `<div class="face"><span class="mp" id="fpic">${c.querySelector('.form .pic').innerHTML}</span><h3 id="fname">${t(c.querySelector('h3').textContent)}</h3><div id="fsub">${t(c.querySelector('.form small').textContent + ' · ' + grp.querySelector('.gh h2').textContent)}</div></div>
<div class="back"><details id="fdet"><summary class="btn main">Show answer</summary>
<div class="row u"><b>U</b><span id="fu">${t(c.querySelector('.row.u span').textContent)}</span></div>
<div class="row w"><b>!</b><span id="fw">${t(c.querySelector('.row.w span').textContent)}</span></div>
<div class="note" id="fnote">${t(c.querySelector('.note').textContent)}</div></details>
<div class="btns jsonly"><button class="btn" id="fn">Next card</button></div></div>`;
    document.querySelector('#practice .sub').textContent = 'Look at the picture and the name. Say what it is for, then tap “Show answer”.';

    // Search box and count only make sense with JavaScript.
    $('q').classList.add('jsonly');
    $('count').classList.add('jsonly');

    // Drop the build-time scripts; add the small runtime script.
    document.querySelectorAll('script').forEach(s => s.remove());
    const rs = document.createElement('script');
    rs.textContent = runtime + '\n' + extra;
    document.body.appendChild(rs);
    document.documentElement.classList.remove('js');
    return '<!DOCTYPE html>\n' + document.documentElement.outerHTML;
  }, [RUNTIME, EXTRA]);

  fs.writeFileSync(OUT, html);
  console.log('Wrote', OUT, Math.round(html.length / 1024) + ' KB');
  await b.close();
})();
