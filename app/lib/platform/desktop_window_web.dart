import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// The desktop app (Tauri) exposes its IPC bridge on this global.
JSObject? get _tauri => globalContext['__TAURI_INTERNALS__'] as JSObject?;

bool get inDesktopShell => _tauri != null;

/// Runs a Tauri window command: start_dragging, minimize, toggle_maximize, close.
void windowCommand(String command) {
  final t = _tauri;
  if (t == null) return;
  final args = JSObject()..['label'] = 'main'.toJS;
  t.callMethod('invoke'.toJS, 'plugin:window|$command'.toJS, args);
}
