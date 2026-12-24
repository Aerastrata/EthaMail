// Window controls for when the website runs inside the EthaMail desktop app,
// which hides the system title bar. Everywhere else these do nothing.
export 'desktop_window_stub.dart'
    if (dart.library.js_interop) 'desktop_window_web.dart';
