import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import 'click_shield.dart';
import 'email_html.dart';

int _nextId = 0;
bool _scriptAdded = false;

void _ensureBlendScript() {
  if (_scriptAdded) return;
  _scriptAdded = true;
  final s = web.HTMLScriptElement()..text = blendScript;
  web.document.head!.appendChild(s);
}

class HtmlView extends StatefulWidget {
  const HtmlView({super.key, required this.html, required this.style});
  final String html;
  final EmailStyle style;

  @override
  State<HtmlView> createState() => _HtmlViewState();
}

class _HtmlViewState extends State<HtmlView> {
  late final String _viewType = 'ethamail-email-${_nextId++}';
  late final web.HTMLIFrameElement _frame;

  @override
  void initState() {
    super.initState();
    _ensureBlendScript();
    _frame = web.HTMLIFrameElement()
      // No allow-scripts: the email's own code never runs (its CSP forbids it
      // too). allow-same-origin only lets the app restyle the loaded document.
      ..setAttribute(
        'sandbox',
        'allow-same-origin allow-popups allow-popups-to-escape-sandbox',
      )
      ..setAttribute('referrerpolicy', 'no-referrer')
      ..style.border = 'none'
      ..style.width = '100%'
      ..style.height = '100%';
    emailClickBlockers.addListener(_syncClicks);
    _syncClicks();
    _frame.addEventListener('load', ((web.Event e) => _onLoad(e)).toJS);
    _render();
    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int _) => _frame,
    );
  }

  void _render() {
    _frame.style.backgroundColor = css(widget.style.page);
    // Match the email's colour scheme so the browser never paints its own
    // default canvas colour behind it.
    _frame.style.colorScheme = widget.style.blend && widget.style.dark
        ? 'dark'
        : 'light';
    _frame.srcdoc = emailDocument(widget.html, widget.style).toJS;
    _waitForContent(++_gen, 0);
  }

  int _gen = 0;

  /// Restyle as soon as the email's text is parsed, without waiting for its
  /// images (the load event does).
  void _waitForContent(int gen, int tries) {
    if (gen != _gen || !mounted || tries > 300) return;
    final doc = _frame.contentDocument;
    if (doc != null &&
        doc.URL == 'about:srcdoc' &&
        doc.readyState != 'loading' &&
        doc.body != null) {
      _onLoad(null);
      return;
    }
    web.window.requestAnimationFrame(
      ((num _) => _waitForContent(gen, tries + 1)).toJS,
    );
  }

  void _onLoad(web.Event? _) {
    final doc = _frame.contentDocument;
    if (doc == null) return;
    final s = widget.style;
    try {
      globalContext.callMethodVarArgs('ethamailBlend'.toJS, [
        doc,
        css(s.ink).toJS,
        css(s.link).toJS,
        s.blend.toJS,
        css(s.page).toJS,
      ]);
    } catch (_) {
      /* the email still shows, just unblended */
    }
  }

  void _syncClicks() {
    _frame.style.pointerEvents = emailClickBlockers.value > 0 ? 'none' : '';
  }

  @override
  void dispose() {
    emailClickBlockers.removeListener(_syncClicks);
    super.dispose();
  }

  @override
  void didUpdateWidget(HtmlView old) {
    super.didUpdateWidget(old);
    if (old.html != widget.html || old.style != widget.style) _render();
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _viewType);
}
