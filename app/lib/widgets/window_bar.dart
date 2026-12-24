import 'package:flutter/material.dart';

import '../platform/desktop_window.dart';
import '../theme.dart';

/// Lets a top bar move the window in the desktop app (drag; double-click to
/// maximise), like a system title bar. A plain pass-through elsewhere.
class WindowDragArea extends StatelessWidget {
  const WindowDragArea({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!inDesktopShell) return child;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => windowCommand('start_dragging'),
      onDoubleTap: () => windowCommand('toggle_maximize'),
      child: child,
    );
  }
}

/// A round close button (GNOME style) at the right end of the top bar, shown
/// in the desktop app only.
class WindowButtons extends StatelessWidget {
  const WindowButtons({super.key});

  @override
  Widget build(BuildContext context) {
    if (!inDesktopShell) return const SizedBox.shrink();
    return const Padding(
      padding: EdgeInsets.only(left: 6, right: 12),
      child: _CloseButton(),
    );
  }
}

class _CloseButton extends StatefulWidget {
  const _CloseButton();

  @override
  State<_CloseButton> createState() => _CloseButtonState();
}

class _CloseButtonState extends State<_CloseButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    return Tooltip(
      message: 'Close EthaMail',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: () => windowCommand('close'),
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: e.ink.withValues(alpha: _hover ? 0.18 : 0.10),
            ),
            child: Icon(Icons.close, size: 15, color: e.ink),
          ),
        ),
      ),
    );
  }
}
