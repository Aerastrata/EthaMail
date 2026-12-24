import 'package:flutter/material.dart';

/// How many [ClickShield]s are showing. While any are, emails don't take
/// clicks (on the web an embedded email would otherwise take every click over
/// it, even where a dialog or the compose window is drawn on top).
final emailClickBlockers = ValueNotifier<int>(0);

/// Marks [child] as drawn over emails, so clicks on it reach the app.
class ClickShield extends StatefulWidget {
  const ClickShield({super.key, required this.child, this.active = true});
  final Widget child;
  final bool active;

  @override
  State<ClickShield> createState() => _ClickShieldState();
}

class _ClickShieldState extends State<ClickShield> {
  @override
  void initState() {
    super.initState();
    if (widget.active) emailClickBlockers.value++;
  }

  @override
  void didUpdateWidget(ClickShield old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) {
      emailClickBlockers.value += widget.active ? 1 : -1;
    }
  }

  @override
  void dispose() {
    if (widget.active) emailClickBlockers.value--;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
