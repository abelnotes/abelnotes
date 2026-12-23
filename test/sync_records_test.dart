// What a restart must remember of a notebook's sync, without an editor.

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:abelnotes/core/providers/canvas/canvas_core.dart';
import 'package:abelnotes/core/providers/canvas/sync_records.dart';
import 'package:abelnotes/core/providers/canvas/sync_session.dart';
import 'package:abelnotes/core/providers/canvas/sync_status.dart';
import 'package:abelnotes/core/providers/canvas_state.dart';
import 'package:abelnotes/shared/models/notebook_format.dart';

class _Core implements CanvasCore {
  _Core(this.ref);
  @override
  final Ref ref;
  @override
  bool isDisposed = false;
  @override
  CanvasState? state;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

typedef _Device = ({SyncSession sync, SyncRecords records, SyncStatus status});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer c;

  _Device start() {
    final core = c.read(Provider((ref) => _Core(ref)));
    final sync = SyncSession(isDisposed: () => core.isDisposed);
    return (
      sync: sync,
      records: SyncRecords(core, sync, storeIsBehind: () => false),
      status: SyncStatus(core, sync),
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    c = ProviderContainer();
  });
  tearDown(() => c.dispose());

  DocumentStructure doc(List<String> pages) => DocumentStructure(
        notebookId: 'n',
        pages: [
          for (final (i, id) in pages.indexed)
            PageEntry(pageId: id, pageNumber: i + 1, fileName: '$id.json'),
        ],
      );

  test('deletes and a waiting commit survive a restart', () async {
    final a = start();
    a.sync.pendingPageDeletes.add('page_003.json');
    a.sync.pendingAssetDeletes.add('images/x.png');
    await a.records.savePendingDeletes('n');
    await a.records
        .savePendingMetaCommit('n', Uint8List.fromList([1, 2, 3]));

    final b = start();
    var waits = 0;
    await b.records.loadPending('n', commitWaits: () => waits++);
    expect(b.sync.pendingPageDeletes, {'page_003.json'});
    expect(b.sync.pendingAssetDeletes, {'images/x.png'});
    expect(b.sync.pendingMetaCommitBytes, [1, 2, 3]);
    expect(waits, 1);
    expect(await b.records.pendingPageDeletes('n'), ['page_003.json']);

    await b.records.savePendingMetaCommit('n', null);
    await start().records.loadPending('n', commitWaits: () => waits++);
    expect(waits, 1);
  });

  test('the merge base is the first one until it is cleared', () async {
    final a = start();
    a.sync.lastSyncedDocument = doc(['p1', 'p2']);
    await a.records.saveUnpushedBase('n');
    a.sync.lastSyncedDocument = doc(['p2', 'p1']);
    await a.records.saveUnpushedBase('n');

    final b = start();
    await b.records.restoreUnpushedBase('n');
    expect(b.sync.lastSyncedDocument!.pages.map((e) => e.pageId), ['p1', 'p2']);

    await b.records.clearUnpushedBase('n');
    final d = start();
    await d.records.restoreUnpushedBase('n');
    expect(d.sync.lastSyncedDocument, isNull);
  });

  test('the badge follows failures and recovers', () {
    final a = start();
    a.sync.consecutiveSyncFailures = 1;
    a.status.recompute();
    expect(a.status.failing.value, isTrue);
    a.sync.consecutiveSyncFailures = 0;
    a.sync.consecutiveFailedPulls = SyncStatus.failedPullsShown - 1;
    a.status.recompute();
    expect(a.status.failing.value, isFalse);
  });
}
