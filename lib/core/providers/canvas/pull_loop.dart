import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'package:abelnotes/config/app_config.dart';
import 'package:abelnotes/core/providers/canvas/canvas_core.dart';
import 'package:abelnotes/core/providers/canvas/sync_pull.dart';
import 'package:abelnotes/core/providers/canvas/sync_session.dart';
import 'package:abelnotes/core/services/sync_thrift.dart';

/// When the open notebook asks the server for changes.
class PullLoop {
  PullLoop(
    this._core,
    this._sync,
    this._pull, {
    required bool Function() isPreview,
    required bool Function() isBusy,
    required void Function() afterPull,
  })  : _isPreview = isPreview,
        _isBusy = isBusy,
        _afterPull = afterPull;

  final CanvasCore _core;
  final SyncSession _sync;
  final SyncPull _pull;
  final bool Function() _isPreview;

  /// The user is moving the page, drawing or erasing right now.
  final bool Function() _isBusy;
  final void Function() _afterPull;

  /// Per-device jitter, so several devices do not ask in step.
  final _jitter = Random();

  void start() {
    _sync.pullTimer?.cancel();
    if (_core.isDisposed) return;
    _sync.pullAbandoned = false;
    // Immediate pull on notebook open — don't wait first interval.
    // Track the future so closeNotebook can await it.
    // _core.isDisposed guard avoids scheduling a pull whose continuation could
    // race a `closeNotebook` issued seconds later on a slow link
    // (downloads keep arriving and try to mutate a torn-down state).
    _sync.pullLoopOn = true;
    _pullThenSchedule();
  }

  /// Runs a pull and arms the next tick only once it has finished, so the
  /// interval reflects how this pull went (the failure backoff counted one
  /// pull late when the next tick was armed at the start).
  void _pullThenSchedule() {
    final f = _pull.pullRemoteChanges();
    _sync.pendingPullFuture = f;
    f.then((_) {}, onError: (_) {}).whenComplete(() {
      if (!_core.isDisposed && _sync.pullLoopOn) _afterPull();
      if (!_core.isDisposed && _sync.pullLoopOn) _schedule();
    });
  }

  /// Restart the pull timer when coming back from a teardown that killed it
  /// (e.g. previous `paused` lifecycle event). No-op if a timer is already
  /// running. Called from the canvas screen on `AppLifecycleState.resumed`.
  void restartIfNeeded() {
    if (_isPreview()) return;
    if (_core.isDisposed) return;
    if (_core.state == null) return;
    if (_sync.pullTimer != null) return;
    debugPrint('[Canvas] Resume: restarting pull timer');
    _sync.idlePullCount = 0;
    start();
  }

  /// Drops a backed-off pull cadence straight back to the fast one: someone
  /// is using this device, so remote edits should show up promptly.
  void wake() {
    if (_sync.idlePullCount < SyncPull.idlePullThreshold) return;
    _sync.idlePullCount = 0;
    if (_sync.pullTimer != null) _schedule();
  }

  /// Self-rescheduling pull tick. Adds random jitter per cycle so multiple
  /// devices don't hit the server in lockstep, and skips firing while a
  /// save() is still holding the sync lock (save releases the lock only
  /// after its remote upload commits — running a pull against our own
  /// half-committed upload would show the just-saved state as a remote
  /// "conflict").
  ///
  /// Adaptive interval: starts at [AppConfig.deltaPullInterval] (2 s) for
  /// snappy convergence right after a notebook open or a real change.
  /// After [SyncPull.idlePullThreshold] consecutive noop pulls we exponentially
  /// back off up to [_idlePullMaxInterval] so an idle notebook doesn't
  /// keep PROPFIND'ing the server and parsing a 215-entry XML payload
  /// every 2 s — that was burning 100 % of one CPU core for no benefit.
  /// On any real change ([_sync.idlePullCount] reset by [_pullRemoteChanges])
  /// we drop straight back to the fast cadence.
  void _schedule() {
    if (_core.isDisposed) return;
    if (_sync.idlePullCount >= SyncPull.deepIdleThreshold)
      unawaited(SyncThrift.refresh());
    final base = _pull.pullIntervalForIdle();
    final jitterMs =
        _jitter.nextInt(AppConfig.deltaPullJitter.inMilliseconds + 1);
    // A deferred batch (web): the rest of the pages come on the next tick,
    // so pull again soon instead of waiting the idle interval.
    final next = _sync.pullDeferred &&
            (_core.state?.pendingRemoteChanges == null) &&
            (_core.state?.pendingConflicts.isEmpty ?? true)
        ? const Duration(milliseconds: 300)
        : base + Duration(milliseconds: jitterMs);
    _sync.pullTimer?.cancel();
    _sync.pullTimer = Timer(next, () {
      if (_core.isDisposed) return;
      // Skip while the user is actively dragging / zooming. The pull's
      // network HEAD response-handling microtasks would otherwise
      // schedule on the same event loop as pointer events, and the
      // resulting context switches show up as occasional pan stutter.
      // The next tick (re-armed below) will fire the moment the user
      // stops moving (the 150 ms guard window naturally lapses).
      //
      // ALSO skip while a pen stroke or eraser drag is mid-flight
      // (pan and zoom are not the only ways to be busy). The safety-net tick runs a full
      // pages/ PROPFIND whose XML parse takes tens of ms on a
      // 400-page notebook; landing that mid-stroke coalesced pointer
      // samples away and segmented the curve being drawn.
      if (_isBusy()) {
        _schedule();
        return;
      }
      // Skip if a pull or save is still in flight. _pull.pullRemoteChanges()
      // early-returns on _sync.isPulling already, but we also want to back off
      // when save() is uploading so a concurrent PROPFIND doesn't see our
      // half-committed delta folder and mis-diagnose it as a remote change.
      if (!_sync.isPulling && _sync.lock == null && !_core.bulkOperationInProgress) {
        _pullThenSchedule();
        return;
      }
      _schedule();
    });
  }
}
