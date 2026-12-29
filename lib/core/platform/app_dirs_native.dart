import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart' as plugin;

export 'package:path_provider/path_provider.dart'
    show getApplicationSupportDirectory, getTemporaryDirectory;

/// The documents folder. A Linux without `xdg-user-dirs` does not name one and
/// the app could not start there: `~/Documents`, as those tools would.
Future<Directory> getApplicationDocumentsDirectory() async {
  try {
    return await plugin.getApplicationDocumentsDirectory();
  } on plugin.MissingPlatformDirectoryException {
    final home = Platform.environment['HOME'] ?? '';
    if (!Platform.isLinux || home.isEmpty) rethrow;
    return Directory(p.join(home, 'Documents')).create(recursive: true);
  }
}
