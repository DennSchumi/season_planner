import 'dart:js_interop';
import 'package:web/web.dart' as web;

void clearBrowserUrlToRootImpl() {
  try {
    web.window.history.replaceState(null, '', '/');
  } catch (_) {}
}

Future<void> reloadWebAppImpl() async {
  try {
    final sw = web.window.navigator.serviceWorker;
    final regs = await sw.getRegistrations().toDart;
    for (final reg in regs.toDart) {
      try {
        await reg.update().toDart;
      } catch (_) {}
    }
  } catch (_) {}
  try {
    web.window.location.reload();
  } catch (_) {}
}
