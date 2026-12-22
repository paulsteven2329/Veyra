import 'main_device.dart'
    if (dart.library.js_interop) 'browser/workspace.dart'
    as platform;

Future<void> main() => platform.main();
