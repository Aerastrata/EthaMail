import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'email_html.dart';

class HtmlView extends StatefulWidget {
  const HtmlView({super.key, required this.html, required this.style});
  final String html;
  final EmailStyle style;

  @override
  State<HtmlView> createState() => _HtmlViewState();
}

class _HtmlViewState extends State<HtmlView> {
  late final WebViewController _c;

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      // JavaScript is on only so the app can restyle the email; the email's
      // own scripts are stripped and blocked by its content security policy
      // (which doesn't apply to code the app injects).
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => _blend(),
          onNavigationRequest: (req) {
            final uri = Uri.tryParse(req.url);
            if (uri != null &&
                (uri.scheme == 'http' ||
                    uri.scheme == 'https' ||
                    uri.scheme == 'mailto')) {
              launchUrl(uri, mode: LaunchMode.externalApplication);
              return NavigationDecision.prevent;
            }
            // Allow only the initial document load.
            return req.isMainFrame && req.url.startsWith('about:')
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
        ),
      );
    _render();
  }

  void _render() {
    _c.setBackgroundColor(widget.style.page);
    _c.loadHtmlString(emailDocument(widget.html, widget.style));
    _poll(++_gen, 0);
  }

  int _gen = 0;

  /// Restyle as soon as the text is parsed rather than after images load.
  Future<void> _poll(int gen, int tries) async {
    await Future.delayed(const Duration(milliseconds: 60));
    if (gen != _gen || !mounted || tries > 30) return;
    _blend();
    _poll(gen, tries + 1);
  }

  void _blend() {
    final s = widget.style;
    final args = [css(s.ink), css(s.link)].map(jsonEncode).join(',');
    final page = jsonEncode(css(s.page));
    _c
        .runJavaScript(
          '$blendScript\nif (document.readyState !== "loading") window.ethamailBlend(document,$args,${s.blend},$page);',
        )
        .catchError((_) {});
  }

  @override
  void didUpdateWidget(HtmlView old) {
    super.didUpdateWidget(old);
    if (old.html != widget.html || old.style != widget.style) _render();
  }

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _c);
}
