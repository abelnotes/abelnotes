// Dependencies point one way: the UI and the features use the core, never the
// reverse, and the parts of the core below the providers don't know them.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

List<String> _imports(String root, RegExp what) => [
      for (final f in Directory(root).listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          for (final l in f.readAsLinesSync())
            if ((l.startsWith('import ') || l.startsWith('export ')) &&
                what.hasMatch(l))
              '${f.path}: $l',
    ];

void main() {
  test('the core does not import features or screens', () {
    expect(_imports('lib/core', RegExp(r'abelnotes/(features|ui)/')), isEmpty);
    expect(_imports('lib/shared', RegExp(r'abelnotes/(core|features|ui)/')),
        isEmpty);
  });

  test('storage, sync and rendering do not import the editor', () {
    final editor = RegExp(r'providers/(canvas_provider|canvas/|notebook_provider)');
    for (final d in const [
      'config', 'e2e', 'native', 'notebook', 'pdf', 'platform',
      'render', 'search', 'services', 'sync', 'vault', //
    ]) {
      expect(_imports('lib/core/$d', editor), isEmpty, reason: d);
    }
  });
}
