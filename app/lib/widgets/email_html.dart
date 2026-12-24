import 'package:flutter/material.dart';

/// How an email body is drawn: on the app's own background ("blended") or on
/// its original white page.
class EmailStyle {
  const EmailStyle({
    required this.blend,
    required this.dark,
    required this.background,
    required this.ink,
    required this.link,
  });
  final bool blend;
  final bool dark;
  final Color background;
  final Color ink;
  final Color link;

  /// Page colour behind the email.
  Color get page => blend ? background : Colors.white;

  @override
  bool operator ==(Object other) =>
      other is EmailStyle &&
      other.blend == blend &&
      other.dark == dark &&
      other.background == background &&
      other.ink == ink &&
      other.link == link;

  @override
  int get hashCode => Object.hash(blend, dark, background, ink, link);
}

String css(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Wrap an email body in a document: links open outside the app, images scale
/// to fit, and scripts are forbidden by a content security policy (on top of
/// the sandbox / disabled JavaScript of the view that shows it).
String emailDocument(String html, EmailStyle s) {
  final body = html.replaceAll(
    RegExp(r'<script\b[\s\S]*?</script\s*>', caseSensitive: false),
    '',
  );
  final ink = s.blend ? css(s.ink) : '#121c1e';
  final link = s.blend ? css(s.link) : '#0a66c2';
  final scheme = s.blend && s.dark ? 'dark' : 'light';
  return '''<!doctype html>
<html><head><meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="script-src 'none'; object-src 'none'; base-uri 'none'">
<meta name="viewport" content="width=device-width, initial-scale=1">
<base target="_blank">
<style>
  :root { color-scheme: $scheme; }
  html, body { background: ${css(s.page)}; }
  body { margin: 0; padding: 18px 22px 28px; color: $ink;
         font-family: Inter, -apple-system, "Segoe UI", Roboto, system-ui, sans-serif;
         font-size: 14.5px; line-height: 1.6; word-wrap: break-word; overflow-wrap: anywhere; }
  a { color: $link; }
  ${s.blend ? hideUntilBlended : ''}
  * { max-width: 100%; box-sizing: border-box; }
  img, video { max-width: 100%; height: auto; border-radius: 12px; }
  table { max-width: 100%; }
  pre { white-space: pre-wrap; }
  blockquote { border-left: 3px solid ${link}55; margin: 0 0 0 2px; padding-left: 12px; }
  ::-webkit-scrollbar { width: 10px; height: 10px; }
  ::-webkit-scrollbar-thumb { background: ${ink}33; border-radius: 10px; border: 2px solid transparent; background-clip: content-box; }
  ::-webkit-scrollbar-track { background: transparent; }
</style></head><body>$body</body></html>''';
}

/// While blending, the email stays hidden until it has been restyled so its
/// original white page never flashes. If restyling never happens, it shows
/// anyway after a moment.
const hideUntilBlended =
    'body { visibility: hidden; animation: eth-show 0s 1.2s forwards; } '
    '@keyframes eth-show { to { visibility: visible; } }';

/// "Dark mode for email", run on the loaded email document: removes light
/// backgrounds so the message sits on the app's own background, and lightens
/// dark text that would end up on a dark background. Coloured buttons and
/// badges keep their colours. Defines `ethamailBlend(doc, ink, link)`.
const blendScript = r'''
window.ethamailBlend = function (doc, lightInk, linkColor, blend, page) {
  var win = doc.defaultView;
  if (!win || !doc.body || doc.__ethBlended) return;
  doc.__ethBlended = true;
  // Shrink emails built for a wide screen (a fixed 600px newsletter on a
  // phone) to fit, like other mail apps do, instead of scrolling sideways.
  // Measured afresh each time, and again once images have loaded.
  function fit() {
    var root = doc.documentElement;
    doc.body.style.removeProperty('zoom');
    var w = root.clientWidth, sw = root.scrollWidth;
    if (w > 0 && sw > w + 2) {
      doc.body.style.setProperty('zoom', String(Math.max(0.35, w / sw)));
    }
  }
  fit();
  win.addEventListener('load', fit);
  win.addEventListener('resize', fit);
  function reveal() { doc.body.style.setProperty('visibility', 'visible', 'important'); }
  function rgb(s) {
    var m = /rgba?\(([^)]+)\)/.exec(s || '');
    if (!m) return null;
    var p = m[1].split(/[ ,\/]+/).filter(Boolean).map(parseFloat);
    if (p.length < 3) return null;
    return { r: p[0], g: p[1], b: p[2], a: p.length > 3 ? p[3] : 1 };
  }
  function lum(c) { return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) / 255; }
  // Grey panels (footers, cards) of any shade are page background too; small
  // grey things like buttons keep theirs.
  function neutral(c) {
    return (Math.max(c.r, c.g, c.b) - Math.min(c.r, c.g, c.b)) / 255 < 0.16;
  }
  function big(el) {
    var r = el.getBoundingClientRect();
    // Panels are wide; buttons and badges are small. A footer is often many
    // short full-width rows, so very wide counts as big at any height.
    return (r.width >= 240 && r.height >= 60) || r.width >= 400;
  }
  var all = Array.prototype.slice.call(doc.querySelectorAll('*'));
  all.forEach(function (el) {
    if (el.tagName === 'IMG' || el.tagName === 'VIDEO') {
      el.style.setProperty('border-radius', '12px', 'important');
    }
  });
  if (!blend) return reveal();
  // The page itself always gets the app's exact background. Left transparent,
  // a dark-mode frame is filled with the browser's own grey instead.
  [doc.documentElement, doc.body].forEach(function (el) {
    el.style.setProperty('background', page, 'important');
  });
  for (var i = 0; i < all.length; i++) {
    var el = all[i];
    if (el === doc.body || el === doc.documentElement) continue;
    var cs = win.getComputedStyle(el);
    // Flat colour "gradients" (a common trick to resist dark mode) on panels.
    var bgi = cs.backgroundImage;
    if (bgi && bgi.indexOf('gradient') >= 0 && bgi.indexOf('url(') < 0 && big(el)) {
      var stops = (bgi.match(/rgba?\([^)]+\)/g) || []).map(rgb);
      if (stops.length && stops.every(function (c) { return c && neutral(c); })) {
        el.style.setProperty('background-image', 'none', 'important');
      }
    }
    var bg = rgb(cs.backgroundColor);
    if (bg && bg.a > 0.05 && (lum(bg) > 0.82 || (neutral(bg) && big(el)))) {
      el.style.setProperty('background-color', 'transparent', 'important');
    }
    if (el.hasAttribute('bgcolor')) {
      var b2 = rgb(win.getComputedStyle(el).backgroundColor);
      if (!b2 || b2.a <= 0.05) el.removeAttribute('bgcolor');
    }
  }
  for (var j = 0; j < all.length; j++) {
    var e = all[j], hasText = false;
    for (var k = 0; k < e.childNodes.length; k++) {
      var n = e.childNodes[k];
      if (n.nodeType === 3 && n.textContent.trim()) { hasText = true; break; }
    }
    if (!hasText) continue;
    var col = rgb(win.getComputedStyle(e).color);
    if (!col || col.a === 0 || lum(col) >= 0.55) continue;
    var node = e, bgLum = null;
    while (node && node !== doc.documentElement) {
      var nb = rgb(win.getComputedStyle(node).backgroundColor);
      if (nb && nb.a > 0.05) { bgLum = lum(nb); break; }
      node = node.parentElement;
    }
    if (bgLum === null || bgLum < 0.5) {
      e.style.setProperty('color', e.tagName === 'A' ? linkColor : lightInk, 'important');
    }
  }
  reveal();
};
''';
