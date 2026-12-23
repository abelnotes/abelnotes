// Pages added on two devices keep the place they were added in.

import 'package:flutter_test/flutter_test.dart';

import 'package:abelnotes/core/sync/page_merge.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

void main() {
  final meta = NotebookMetadata(
      id: 'nb', title: 't', createdAt: DateTime(2026), modifiedAt: DateTime(2026));
  DocumentStructure doc(String names) =>
      DocumentStructure(notebookId: 'nb', pages: [
        for (final (i, n) in names.split(' ').indexed)
          PageEntry(pageId: n, pageNumber: i + 1, fileName: n),
      ]);
  String merge(String base, String local, String remote, {String gone = ''}) {
    final all = {...local.split(' '), ...remote.split(' ')}
      ..removeAll(gone.split(' '));
    final d = merge3Way(
      baseMeta: meta,
      localMeta: meta,
      remoteMeta: meta,
      baseDoc: doc(base),
      localDoc: doc(local),
      remoteDoc: doc(remote),
      survivingFileNames: all,
    ).document;
    expect([for (final p in d.pages) p.pageNumber],
        [for (var i = 1; i <= d.pages.length; i++) i]);
    return d.pages.map((p) => p.fileName).join(' ');
  }

  test('a page added here in the middle stays there', () {
    expect(merge('1 2 3 4', '1 2 x 3 4', '1 2 3 4'), '1 2 x 3 4');
    expect(merge('1 2 3', 'x y 1 2 3', '1 2 3'), 'x y 1 2 3');
    expect(merge('1 2 3', '1 2 3 x', '1 2 3'), '1 2 3 x');
  });

  test('added on both sides, each in its place', () {
    expect(merge('1 2 3 4', '1 x 2 3 4', '1 2 3 y 4'), '1 x 2 3 y 4');
  });

  test('both devices end with the same order', () {
    const base = '1 2 3', a = '1 a 2 3', b = '1 b 2 3';
    final onB = merge(base, b, a); // a went up first
    expect(onB.split(' ').toSet(), {'1', 'a', 'b', '2', '3'});
    expect(merge(a, a, onB), onB);
  });

  test('added next to a page deleted elsewhere', () {
    expect(merge('1 2 3', '1 2 x 3', '1 3', gone: '2'), '1 x 3');
  });

  test('a reorder there keeps what was added here behind its page', () {
    expect(merge('1 2 3', '1 2 x 3', '3 2 1'), '3 2 x 1');
  });
}
