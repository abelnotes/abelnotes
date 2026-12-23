// The page net on the C engine (packages/circuit_engine/src/page_groups.c),
// as WebAssembly in the engine's worker on the web.
export 'page_net_stub.dart' show PageNetResult;
export 'page_net_stub.dart' if (dart.library.ffi) 'page_net_ffi.dart' if (dart.library.js_interop) 'page_net_web.dart';
