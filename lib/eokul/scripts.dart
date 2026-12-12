import 'dart:convert';

/// Reads every visible data table on the page (and in same-site frames) and
/// posts it to the app through the `Planner` channel. Also watches the page,
/// so content that e-Okul swaps in without a full reload is saved too.
const captureScript = r'''
(function () {
  function txt(el) {
    return (el.innerText || el.textContent || '')
      .replace(/ /g, ' ').replace(/[ \t]+/g, ' ').replace(/\n\s*\n+/g, '\n').trim();
  }
  function visible(el) {
    try {
      var st = el.ownerDocument.defaultView.getComputedStyle(el);
      var r = el.getBoundingClientRect();
      return st.display !== 'none' && st.visibility !== 'hidden' && (r.width > 0 || r.height > 0);
    } catch (e) { return true; }
  }
  function docs() {
    var out = [document];
    var fr = document.querySelectorAll('iframe,frame');
    for (var i = 0; i < fr.length; i++) {
      try { if (fr[i].contentDocument) out.push(fr[i].contentDocument); } catch (e) {}
    }
    return out;
  }
  function heading(d) {
    var sel = 'h1,h2,h3,h4,legend,.baslik,.panel-title,.card-title,.page-title,[id*="Baslik"],[id*="baslik"],[id*="lblTitle"],[id*="lblSayfa"]';
    var c = d.querySelectorAll(sel);
    for (var i = 0; i < c.length; i++) {
      var t = txt(c[i]);
      if (t && t.length < 80 && visible(c[i])) return t;
    }
    return '';
  }
  // The nearest short text above a table: its caption, an earlier sibling, or an
  // earlier sibling of one of its parents (e-Okul puts the subject name there).
  function label(tb) {
    if (tb.caption) { var c = txt(tb.caption); if (c) return c; }
    var el = tb;
    for (var depth = 0; el && depth < 6; depth++) {
      var p = el.previousElementSibling;
      for (var n = 0; p && n < 4; n++) {
        if (!(p.tagName === 'TABLE' && p.rows && p.rows.length > 1) && !p.querySelector('table table')) {
          var t = txt(p);
          if (t && t.length <= 80 && !/^[\d\s.,]+$/.test(t)) return t.split('\n')[0].trim();
        }
        p = p.previousElementSibling;
      }
      el = el.parentElement;
      if (el && /^(BODY|FORM|HTML)$/.test(el.tagName)) break;
    }
    return '';
  }
  function tables(d) {
    var out = [];
    var all = d.querySelectorAll('table');
    for (var i = 0; i < all.length; i++) {
      var tb = all[i];
      if (!visible(tb) || tb.querySelector('table')) continue;
      var rows = [], cells = 0;
      for (var r = 0; r < tb.rows.length && rows.length < 250; r++) {
        var row = [], cs = tb.rows[r].cells;
        for (var c = 0; c < cs.length && row.length < 40; c++) {
          var t = txt(cs[c]), span = Math.min(cs[c].colSpan || 1, 10);
          for (var k = 0; k < span; k++) row.push(t);
        }
        if (row.join('').trim() === '') continue;
        rows.push(row); cells += row.length;
      }
      if (rows.length < 2 || cells < 4) continue;
      out.push({caption: label(tb), rows: rows});
    }
    return out;
  }
  function capture() {
    try {
      var ds = docs(), all = [], head = '', body = '';
      for (var i = 0; i < ds.length; i++) {
        all = all.concat(tables(ds[i]));
        if (!head) head = heading(ds[i]);
        if (ds[i].body) body += '\n' + txt(ds[i].body).slice(0, 6000);
      }
      var login = !!document.querySelector('input[type=password]') ||
        !!document.querySelector('input[id*="uvenlik"],input[name*="uvenlik"],input[id*="aptcha"],input[name*="aptcha"]') ||
        /güvenlik kodu|guvenlik kodu/i.test(body) && all.length === 0;
      Planner.postMessage(JSON.stringify({
        type: 'page', url: location.href, title: document.title || '', heading: head,
        tables: all, text: body.slice(0, 6000), isLogin: login
      }));
    } catch (e) {
      Planner.postMessage(JSON.stringify({type: 'error', message: String(e)}));
    }
  }
  window.__plannerCapture = capture;
  if (!window.__plannerObserver && document.body) {
    var timer = null;
    window.__plannerObserver = new MutationObserver(function () {
      clearTimeout(timer);
      timer = setTimeout(capture, 1200);
    });
    window.__plannerObserver.observe(document.body, {childList: true, subtree: true});
  }
  capture();
})();
''';

/// Types the saved TC and school number into the e-Okul login form and puts
/// the cursor in the security code box. Never touches the security code.
String autofillScript(String tc, String schoolNo) => '''
(function (tc, no) {
  function setv(el, v) {
    if (!el || !v || el.value) return false;
    var d = Object.getOwnPropertyDescriptor(Object.getPrototypeOf(el), 'value');
    if (d && d.set) d.set.call(el, v); else el.value = v;
    el.dispatchEvent(new Event('input', {bubbles: true}));
    el.dispatchEvent(new Event('change', {bubbles: true}));
    return true;
  }
  function strong(el) {
    return ((el.id || '') + ' ' + (el.name || '') + ' ' + (el.placeholder || '') + ' ' +
      (el.getAttribute('aria-label') || '')).toLowerCase();
  }
  function weak(el) {
    var t = '';
    if (el.id) { var l = document.querySelector('label[for="' + el.id + '"]'); if (l) t = l.textContent || ''; }
    if (!t && el.previousElementSibling) t = (el.previousElementSibling.textContent || '').slice(0, 40);
    return t.toLowerCase();
  }
  function kind(k) {
    if (/tc|kimlik/.test(k)) return 'tc';
    if (/g[uü]venlik|captcha|dogrulama|doğrulama|kod/.test(k)) return 'code';
    if (/okul|ogrno|ogrenci|öğrenci|numara|no\\b/.test(k)) return 'no';
    return '';
  }
  var ins = document.querySelectorAll('input');
  var filled = 0, code = null;
  for (var i = 0; i < ins.length; i++) {
    var el = ins[i], ty = (el.type || 'text').toLowerCase();
    if (['text', 'tel', 'number', ''].indexOf(ty) < 0) continue;
    var k = kind(strong(el)) || kind(weak(el));
    if (k === 'tc' && setv(el, tc)) filled++;
    else if (k === 'no' && setv(el, no)) filled++;
    else if (k === 'code' && !code) code = el;
  }
  if (code && filled > 0) { try { code.focus(); } catch (e) {} }
  Planner.postMessage(JSON.stringify({type: 'autofill', filled: filled, code: !!code}));
})(${jsonEncode(tc)}, ${jsonEncode(schoolNo)});
''';

/// On e-Devlet's "Öğrenci Bilgi Sistemi" page: is this a login screen, and
/// which students have a "Veli Bilgilendirme Sistemine Bağlan" button?
const probeScript = r'''
(function () {
  function txt(el) { return ((el && (el.innerText || el.textContent || el.value)) || '').replace(/\s+/g, ' ').trim(); }
  var students = [];
  var rows = document.querySelectorAll('table tr');
  for (var i = 0; i < rows.length; i++) {
    var cells = rows[i].querySelectorAll('td');
    if (cells.length < 2) continue;
    var btn = rows[i].querySelector('a,button,input[type=submit],input[type=button]');
    if (!btn) continue;
    var t = txt(btn).toLowerCase();
    if (t.indexOf('bağlan') < 0 && t.indexOf('baglan') < 0 && t.indexOf('veli') < 0) continue;
    students.push({name: txt(cells[0]), no: txt(cells[1]), row: i});
  }
  var login = students.length === 0 && (
    /giris\.turkiye\.gov\.tr|\/giris|login/i.test(location.href) ||
    !!document.querySelector('input[type=password]') ||
    !!document.querySelector('a[href*="giris"],form[action*="giris"]') && !document.querySelector('a[href*="cikis"]'));
  Planner.postMessage(JSON.stringify({type: 'probe', url: location.href, login: login, students: students}));
})();
''';

/// Presses the "Bağlan" button in the row of the student with this school number.
String clickStudentScript(String no) => '''
(function (no) {
  function txt(el) { return ((el && (el.innerText || el.textContent || el.value)) || '').replace(/\\s+/g, ' ').trim(); }
  var rows = document.querySelectorAll('table tr');
  for (var i = 0; i < rows.length; i++) {
    var cells = rows[i].querySelectorAll('td');
    if (cells.length < 2 || txt(cells[1]) !== no) continue;
    var btn = rows[i].querySelector('a,button,input[type=submit],input[type=button]');
    if (btn) {
      Planner.postMessage(JSON.stringify({type: 'clicked', ok: true}));
      btn.click();
      return;
    }
  }
  Planner.postMessage(JSON.stringify({type: 'clicked', ok: false}));
})(${jsonEncode(no)});
''';

/// Links in the e-Okul VBS menu (same site, .aspx pages), also inside frames.
const menuScript = r'''
(function () {
  var out = [], seen = {};
  function scan(d) {
    var as = d.querySelectorAll('a[href]');
    for (var i = 0; i < as.length; i++) {
      var h = as[i].href || '';
      if (!/\.aspx/i.test(h) || !/meb\.gov\.tr/i.test(h) || seen[h]) continue;
      seen[h] = 1;
      out.push({text: (as[i].innerText || as[i].title || '').replace(/\s+/g, ' ').trim().slice(0, 60), href: h});
    }
  }
  scan(document);
  var fr = document.querySelectorAll('iframe,frame');
  for (var i = 0; i < fr.length; i++) { try { if (fr[i].contentDocument) scan(fr[i].contentDocument); } catch (e) {} }
  Planner.postMessage(JSON.stringify({type: 'menu', url: location.href, links: out}));
})();
''';

/// Clicks the first visible menu item whose text matches [pattern] (a JS regex
/// source), for menus that work with postbacks instead of links.
String clickTextScript(String pattern) => '''
(function (src) {
  var re = new RegExp(src, 'i');
  function docs() {
    var out = [document];
    var fr = document.querySelectorAll('iframe,frame');
    for (var i = 0; i < fr.length; i++) { try { if (fr[i].contentDocument) out.push(fr[i].contentDocument); } catch (e) {} }
    return out;
  }
  var ds = docs();
  for (var k = 0; k < ds.length; k++) {
    var els = ds[k].querySelectorAll('a,button,input[type=submit],input[type=button],li,span,div');
    for (var i = 0; i < els.length; i++) {
      var el = els[i];
      var t = (el.innerText || el.value || '').replace(/\\s+/g, ' ').trim();
      if (!t || t.length > 50 || !re.test(t)) continue;
      if (el.children.length > 2) continue;
      var target = el.closest('a,button') || el;
      Planner.postMessage(JSON.stringify({type: 'clickedText', ok: true, text: t}));
      target.click();
      return;
    }
  }
  Planner.postMessage(JSON.stringify({type: 'clickedText', ok: false}));
})(${jsonEncode(pattern)});
''';
