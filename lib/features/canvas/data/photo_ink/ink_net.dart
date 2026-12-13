// The photo-to-ink net (assets/models/photo_ink.abnn) on the native engine
// (packages/circuit_engine, abnn_inkseg), as WebAssembly in the engine's
// worker on the web.
export 'ink_net_stub.dart'
    if (dart.library.ffi) 'ink_net_ffi.dart'
    if (dart.library.js_interop) 'ink_net_web.dart';
