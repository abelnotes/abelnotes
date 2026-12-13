// Turning chunk writes on: the readers gate in document.json, baselines
// seeded from an earlier session, the chunk limit and the orphan sweep.
// Design: lib/core/sync/README.md, "Readers gate" and "Seeded baselines".

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/notebook/page_codec.dart';
import 'package:abelnotes/core/services/sync_baselines.dart';
import 'package:abelnotes/core/services/sync_service.dart';
import 'package:abelnotes/core/sync/stroke_ops.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

import 'support/fake_remote_store.dart';

ContentElement line(String id, double y, {double x = 10.0004}) =>
    ContentElement.stroke(
      id: id,
      zIndex: 0,
      data: StrokeData(points: [
        StrokePoint(x: x, y: y + 0.12345, pressure: 0.61234, timestamp: 1781849370321),
        StrokePoint(x: x + 90.3333, y: y, pressure: 0.5, timestamp: 1781849370330),
      ]),
    );

PageData page(List<ContentElement> content) => PageData(
      pageId: 'pg-a',
      pageNumber: 1,
      width: 595,
      height: 842,
      layers: RenderingLayers(content: content),
      modifiedAt: DateTime.utc(2026, 11, 25, 10, 0, 0, 123),
    );

PageData plus(PageData p, ContentElement e) =>
    page([...p.layers.content, e]);

const nb = 'nb';
const fn = 'page_001.json';
const dir = '/AbelNotes/_delta/nb/';
const docPath = '${dir}document.json';
final _now = DateTime(2026);
final meta = NotebookMetadata(id: nb, title: 't', createdAt: _now, modifiedAt: _now);
const doc = DocumentStructure(notebookId: nb, pages: [
  PageEntry(pageId: 'pg-a', pageNumber: 1, fileName: fn),
]);

void main() {
  late FakeRemoteStore store;

  setUp(() {
    StrokeOps.restoreDefaults();
    StrokeOps.write = true;
    store = FakeRemoteStore();
  });
  tearDown(StrokeOps.restoreDefaults);

  /// One device: pushes over what it last wrote, like the editor does.
  Future<({String page, String? doc})> push(SyncService s, PageData p,
      {String? base, String? docBase, PageData? baseline}) async {
    final r = await s.syncDelta(
      notebookId: nb,
      metadata: meta,
      document: doc,
      dirtyPages: {fn: p},
      pageBaseVersions: {if (base != null) fn: base},
      documentBaseVersion: docBase,
      pageBaselines: {if (baseline != null) fn: baseline},
    );
    return (page: r.pageEtags[fn]!, doc: r.docVersion);
  }

  int chunkFiles() =>
      store.files.keys.where((k) => k.contains(StrokeOps.folder)).length;

  /// Sets the mark in the server's document.json, as a writer long ago.
  void markSince(Duration ago) {
    final j = jsonDecode(utf8.decode(store.files[docPath]!)) as Map;
    j[StrokeOps.readersKey] =
        DateTime.now().subtract(ago).millisecondsSinceEpoch;
    store.files[docPath] = utf8.encode(jsonEncode(j));
  }

  group('readers gate', () {
    test('ships on, with a hold of two weeks', () {
      expect(StrokeOps.read, isTrue);
      expect(StrokeOps.write, isTrue);
      expect(StrokeOps.readersHold, const Duration(days: 14));
      expect(readersGateOpen(null), isFalse);
      final now = DateTime(2026, 11, 25);
      int ago(int days) =>
          now.subtract(Duration(days: days)).millisecondsSinceEpoch;
      expect(readersGateOpen(ago(13), now), isFalse);
      expect(readersGateOpen(ago(14), now), isTrue);
      expect(readersGateOpen(ago(-1), now), isFalse, reason: 'future');
    });

    test('a writer marks document.json and keeps the mark it found', () async {
      final a = SyncService(store);
      final p0 = page([line('a', 1)]);
      final r0 = await push(a, p0);
      final since = readersSinceOf(store.files[docPath]!);
      expect(since, isNotNull);
      expect(DateTime.now().millisecondsSinceEpoch - since!, lessThan(60000));
      // Old document fields are all still there for older releases.
      final j = jsonDecode(utf8.decode(store.files[docPath]!)) as Map;
      expect(DocumentStructure.fromJson(Map<String, dynamic>.from(j)), doc);

      await push(a, plus(p0, line('b', 2)), base: r0.page, docBase: r0.doc);
      expect(readersSinceOf(store.files[docPath]!), since);
    });

    test('within the hold every save writes the page', () async {
      final a = SyncService(store);
      final p0 = page([line('a', 1)]);
      final r0 = await push(a, p0);
      final p1 = plus(p0, line('b', 2));
      await push(a, p1, base: r0.page, docBase: r0.doc, baseline: p0);
      expect(chunkFiles(), 0);
      expect(a.chunkWritesOpen(nb), isFalse);
    });

    test('past the hold a save writes a chunk', () async {
      final a = SyncService(store);
      final p0 = page([line('a', 1)]);
      final r0 = await push(a, p0);
      markSince(const Duration(days: 15));
      // The cached mark is the fresh one: a new service reads the server's.
      final b = SyncService(store);
      final v = (await b.getRemotePageEtags(nb))[fn]!;
      final pulled = await b.downloadDeltaPage(nb, fn, version: v);
      store.calls.clear();
      await push(b, plus(pulled, line('b', 2)),
          base: v, docBase: null, baseline: pulled);
      expect(chunkFiles(), 1);
      expect(store.calls.where((c) => c == 'download $docPath'), hasLength(1),
          reason: 'an unknown document version is read once');
      expect(b.chunkWritesOpen(nb), isTrue);
      expect(r0.page, isNotEmpty);
    });

    for (final (name, read) in [
      ('a release without chunks', false),
      ('0.38.2 (read on, write off)', true),
    ]) {
      test('$name saving drops the mark: the writer goes back to page writes '
          'and restarts the hold', () async {
        StrokeOps.readersHold = Duration.zero;
        final a = SyncService(store);
        final p0 = page([line('a', 1)]);
        final r0 = await push(a, p0);
        final p1 = plus(p0, line('b', 2));
        final r1 = await push(a, p1, base: r0.page, docBase: r0.doc, baseline: p0);
        expect(chunkFiles(), 1, reason: 'gate open with no hold');

        StrokeOps.read = read;
        StrokeOps.write = false;
        final old = SyncService(store);
        final v = (await old.getRemotePageEtags(nb))[fn]!;
        final seen = await old.downloadDeltaPage(nb, fn, version: v);
        await old.syncDelta(
          notebookId: nb,
          metadata: meta,
          document: doc,
          dirtyPages: {fn: plus(seen, line('o', 3))},
          pageBaseVersions: {fn: v},
        );
        expect(readersSinceOf(store.files[docPath]!), isNull);

        StrokeOps.read = true;
        StrokeOps.write = true;
        StrokeOps.readersHold = const Duration(days: 14);
        final v2 = (await a.getRemotePageEtags(nb))[fn]!;
        final meta2 = await a.downloadDeltaMetaVersioned(nb);
        expect(a.chunkWritesOpen(nb), isFalse);
        final pulled = await a.downloadDeltaPage(nb, fn, version: v2);
        final before = chunkFiles();
        await push(a, plus(pulled, line('c', 4)),
            base: v2, docBase: meta2.docVersion, baseline: pulled);
        expect(chunkFiles(), lessThanOrEqualTo(before));
        expect(
            store.calls.where((c) =>
                c.contains(StrokeOps.folder) && c.startsWith('upload-atomic')),
            hasLength(1),
            reason: 'only the chunk written while the gate was open');
        final since = readersSinceOf(store.files[docPath]!)!;
        expect(DateTime.now().millisecondsSinceEpoch - since, lessThan(60000),
            reason: 'hold restarts now');
        expect(r1.page, isNotEmpty);
      });
    }

    test('a stale cached mark: the chunk goes up, the document precondition '
        'fails, and after the pull the retry folds it into a page write',
        () async {
      StrokeOps.readersHold = Duration.zero;
      final a = SyncService(store);
      final p0 = page([line('a', 1)]);
      final r0 = await push(a, p0);
      final p1 = plus(p0, line('b', 2));
      final r1 = await push(a, p1, base: r0.page, docBase: r0.doc, baseline: p0);

      // An old release rewrites document.json (no mark) behind A's back.
      StrokeOps.read = false;
      await SyncService(store).syncDelta(
        notebookId: nb,
        metadata: meta,
        document: doc,
        dirtyPages: const {},
      );
      StrokeOps.read = true;
      expect(readersSinceOf(store.files[docPath]!), isNull);

      final p2 = plus(p1, line('c', 3));
      await expectLater(
          push(a, p2, base: r1.page, docBase: r1.doc, baseline: p1),
          throwsA(isA<RemotePagesChangedException>()));
      expect(a.chunkWritesOpen(nb), isNull, reason: 'cache dropped');

      final v = (await a.getRemotePageEtags(nb))[fn]!;
      final m = await a.downloadDeltaMetaVersioned(nb);
      expect(a.chunkWritesOpen(nb), isFalse);
      final pulled = await a.downloadDeltaPage(nb, fn, version: v);
      await push(a, pulled, base: v, docBase: m.docVersion, baseline: pulled);
      expect(chunkFiles(), 0, reason: 'folded and deleted');
      StrokeOps.read = false;
      final snap = await SyncService(store).downloadDeltaPage(nb, fn);
      expect([for (final e in snap.layers.content) e.id]..sort(),
          ['a', 'b', 'c']);
    });

    test('a mark in the future is written back as now', () async {
      final a = SyncService(store);
      await push(a, page([line('a', 1)]));
      markSince(const Duration(days: -30));
      final b = SyncService(store);
      await push(b, page([line('a', 1)]), docBase: null);
      final since = readersSinceOf(store.files[docPath]!)!;
      expect(since, lessThanOrEqualTo(DateTime.now().millisecondsSinceEpoch));
    });

    test('flags off: nothing marks the document', () async {
      StrokeOps.write = false;
      await push(SyncService(store), page([line('a', 1)]));
      expect(readersSinceOf(store.files[docPath]!), isNull);
      expect(utf8.decode(store.files[docPath]!),
          isNot(contains(StrokeOps.readersKey)));
    });
  });

  group('fingerprints', () {
    test('equal content gives an equal print, through both page codecs', () {
      final p = page([line('a', 1), line('b', 2.5)]);
      final print = pageFingerprint(p);
      final viaJson = decodePageBytes(utf8.encode(compactPageJson(p)));
      expect(pageFingerprint(viaJson), print);
      final bin = binaryPageBytes(p);
      if (bin != null) {
        expect(pageFingerprint(decodePageBytes(bin)), print);
      }
      expect(pageFingerprint(page([line('b', 2.5), line('a', 1)])), print,
          reason: 'order is not content');
    });

    test('any change changes it', () {
      final p = page([line('a', 1)]);
      final print = pageFingerprint(p);
      expect(pageFingerprint(page([line('a', 1.01)])), isNot(print));
      expect(pageFingerprint(plus(p, line('b', 2))), isNot(print));
      expect(pageFingerprint(page([])), isNot(print));
      expect(pageFingerprint(p.copyWith(width: 600)), isNot(print));
      expect(pageFingerprint(p.copyWith(modifiedAt: DateTime.utc(2027))),
          isNot(print));
    });
  });

  group('seeded baselines', () {
    setUp(() => StrokeOps.readersHold = Duration.zero);

    /// Session 1 writes the page twice; returns its prints and versions.
    Future<({Map<String, ({String version, String print})> prints,
        String version, String? docVersion, PageData page})> session1() async {
      final a = SyncService(store);
      final p0 = page([line('a', 1)]);
      final r0 = await push(a, p0);
      final p1 = plus(p0, line('b', 2));
      final r1 = await push(a, p1, base: r0.page, docBase: r0.doc, baseline: p0);
      return (prints: a.opsPrints(nb), version: r1.page, docVersion: r1.doc, page: p1);
    }

    test('the first save of a new session is a chunk when the page on disk '
        'is what the server held', () async {
      final s1 = await session1();
      expect(s1.prints[fn]!.version, s1.version);
      final onDisk = decodePageBytes(encodePageBytes(s1.page));
      final a2 = SyncService(store)..offerOpsSeeds(nb, s1.prints);
      final before = chunkFiles();
      await push(a2, plus(onDisk, line('c', 3)),
          base: s1.version, docBase: s1.docVersion, baseline: onDisk);
      expect(chunkFiles(), before + 1);
      final reader = SyncService(store);
      final v = (await reader.getRemotePageEtags(nb))[fn]!;
      final got = await reader.downloadDeltaPage(nb, fn, version: v);
      expect([for (final e in got.layers.content) e.id]..sort(), ['a', 'b', 'c']);
    });

    test('a page on disk that differs (an unpushed erase) writes the page',
        () async {
      final s1 = await session1();
      final erased = page([line('a', 1)]); // b erased offline, not pushed
      final a2 = SyncService(store)..offerOpsSeeds(nb, s1.prints);
      final before = chunkFiles();
      await push(a2, plus(erased, line('c', 3)),
          base: s1.version, docBase: s1.docVersion, baseline: erased);
      expect(chunkFiles(), lessThanOrEqualTo(before));
      StrokeOps.read = false;
      final snap = await SyncService(store).downloadDeltaPage(nb, fn);
      expect([for (final e in snap.layers.content) e.id]..sort(), ['a', 'c']);
    });

    test('a seed for another version is not used', () async {
      final s1 = await session1();
      final a2 = SyncService(store)
        ..offerOpsSeeds(nb, {fn: (version: 'other', print: s1.prints[fn]!.print)});
      final before = chunkFiles();
      await push(a2, plus(s1.page, line('c', 3)),
          base: s1.version, docBase: s1.docVersion, baseline: s1.page);
      expect(chunkFiles(), lessThanOrEqualTo(before));
    });

    test('a downloaded page is no seed: only what this device wrote', () async {
      final s1 = await session1();
      final b = SyncService(store);
      final v = (await b.getRemotePageEtags(nb))[fn]!;
      await b.downloadDeltaPage(nb, fn, version: v);
      expect(b.opsPrints(nb), isEmpty);
      expect(s1.prints, isNotEmpty);
    });

    test('kept in the baseline file, only at the version it describes',
        () async {
      SharedPreferences.setMockInitialValues({});
      final tmp = await Directory.systemTemp.createTemp('ops_prints');
      addTearDown(() => tmp.delete(recursive: true));
      const id = 'srv';
      await SyncBaselines.write(tmp.path, nb, id,
          pageEtags: {fn: 'v1', 'page_002.json': 'w1'},
          opsPrints: {
            fn: (version: 'v1', print: 'p1'),
            'page_002.json': (version: 'old', print: 'p2'),
          });
      expect(await SyncBaselines.readOpsPrints(tmp.path, nb, id),
          {fn: (version: 'v1', print: 'p1')});
      // A pull moves the page on: its print no longer describes it.
      await SyncBaselines.write(tmp.path, nb, id, pageEtags: {fn: 'v2'});
      expect(await SyncBaselines.readOpsPrints(tmp.path, nb, id), isEmpty);
      // The pull baseline itself is unchanged by the extra key.
      final base = await SyncBaselines.read(tmp.path, nb, id);
      expect(base.pageEtags, {fn: 'v2'});
    });
  });

  test('the chunk limit compacts at 64 live chunks', () async {
    expect(StrokeOps.maxLiveChunks, 64);
    expect(StrokeOps.pauseCompactFrom, lessThan(StrokeOps.maxLiveChunks));
  });
}
