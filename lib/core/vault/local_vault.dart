/// Sealing of the files this device keeps. Design: README.md beside this.
library;

export 'local_vault_io.dart' if (dart.library.js_interop) 'local_vault_web.dart';
export 'local_vault_errors.dart';
export 'vault_file.dart';
