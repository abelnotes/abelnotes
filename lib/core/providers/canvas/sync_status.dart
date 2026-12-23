import 'package:flutter/foundation.dart';

import 'package:abelnotes/core/providers/canvas/canvas_core.dart';
import 'package:abelnotes/core/providers/canvas/sync_session.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart'
    show notebookListProvider;
import 'package:abelnotes/core/services/session_health.dart';

/// What the user is told about the open notebook's sync: the editor's badge
/// and the library's notices.
class SyncStatus {
  SyncStatus(this._core, this._sync);

  final CanvasCore _core;
  final SyncSession _sync;

  /// Failed pulls in a row from which the badge says so.
  static const int failedPullsShown = 5;

  final ValueNotifier<bool> failing = ValueNotifier<bool>(false);

  /// Drives the library's out-of-space notice, which only the library's own
  /// sync used to set and nothing ever cleared.
  void reportStorageFull(bool full) {
    try {
      final n = _core.ref.read(notebookListProvider.notifier).storageFull;
      if (n.value != full) n.value = full;
    } catch (_) {}
  }

  /// Keeps the library's "server not reachable" notice in step with what
  /// the editor sees.
  void reportReachable(bool reachable) {
    try {
      final n = _core.ref.read(notebookListProvider.notifier).serverUnreachable;
      if (n.value == reachable) n.value = !reachable;
    } catch (_) {}
  }

  void recompute() {
    if (_core.isDisposed) return; // a push that finished after the editor closed
    final next = _sync.consecutiveSyncFailures > 0 ||
        _sync.pendingMetaCommitBytes != null ||
        _sync.pullUnreachable ||
        _sync.consecutiveFailedPulls >= failedPullsShown;
    if (next) SessionHealth.markTrouble();
    if (failing.value != next) failing.value = next;
  }
}
