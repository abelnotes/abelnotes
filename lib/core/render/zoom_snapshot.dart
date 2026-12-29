import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'package:abelnotes/shared/models/notebook_format.dart';


/// [area] of a tile bitmap as it looks now, found at [from] in [image].
typedef TilePatch = ({ui.Rect area, ui.Offset from, ui.Image image});

/// Raster stand-in for the static page layers while the zoom is changing.
///
/// A vector picture is stroked again on every frame of a zoom gesture (a page
/// traced from a photo: 30 ms on a PC without a GPU, 4 ms as a bitmap).
/// While it moves, the tiles already on screen are drawn with the live
/// transform, and the page around them comes from [cells], built a few a frame.
/// Once the zoom stops for [settle] crisp tiles replace them, a few a frame.
class ZoomSnapshot extends ChangeNotifier {
  static const settle = Duration(milliseconds: 140);

  /// The page in [grid] x [grid] bitmaps at a capped density, of the page state
  /// [cellPage]; only those the zoom has shown exist.
  static const int grid = 4;
  final Map<int, ui.Image> cells = {};
  Object? cellPage;
  Object? _cellContent;
  double cellPx = 1;

  /// The tiles on screen when the zoom began, [backK] device px per page unit.
  final Map<int, ui.Image> back = {};
  Object? _backPage;
  Object? _backContent;
  double backK = 1;
  ui.Rect? backRegion;

  Object? _lastPage;
  double? _lastZoom;
  bool _zooming = false;
  Timer? _timer;
  bool _broken = false;

  // Bitmap tiles of the static layers at one scale, anchored to the page so
  // panning keeps them; see CanvasRenderEngine._paintLiveBitmap.
  final Map<int, ui.Image> liveTiles = {};
  Object? livePage;
  /// What the tiles show besides the page (selection, images), and their scale.
  (Object, double)? liveKey;

  /// What the tiles are cut from, in page units.
  ui.Rect? liveRegion;

  /// Every tile of the last view was there.
  bool liveWhole = false;

  /// Spots of the bitmap whose strokes changed (erased), in its device
  /// pixels, by the tile they lie in: painted as vectors until merged into it.
  final Map<int, List<ui.Rect>> staleSpots = {};

  /// All that [staleSpots] lack, when that is only strokes on top.
  List<StrokeElement>? staleAdded;

  /// The page content whose strokes all have their reach worked out.
  Object? reachOf;

  /// What changed on a tile since it was made, newest last, drawn over it.
  /// Remaking the tile would cost by its size: on the web the pixels of every
  /// new bitmap go through the CPU.
  final Map<int, List<TilePatch>> patches = {};
  final Map<int, List<TilePatch>> backPatches = {};

  /// Pixels of the bitmaps made for [patches] since there were none.
  int patchPixels = 0;

  /// When each stale tile last changed, on [clock].
  final Map<int, int> staleSince = {};
  final Stopwatch clock = Stopwatch()..start();

  /// The empty sheet, replayed under every stale spot.
  ui.Picture? _sheet;
  Object? _sheetKey;

  ui.Picture sheet(Object key, ui.Picture Function() record) {
    if (_sheet == null || _sheetKey != key) {
      _sheet?.dispose();
      _sheet = record();
      _sheetKey = key;
    }
    return _sheet!;
  }

  /// Tiles on the way, by quarters (null = off the page), of [_piecesPage].
  final Map<int, List<ui.Image?>> _pieces = {};
  Object? _piecesPage;

  List<ui.Image?> piecesOf(Object page, int id) {
    if (!identical(page, _piecesPage)) dropPieces();
    _piecesPage = page;
    return _pieces[id] ??= [];
  }

  /// [id] null = all of them.
  void dropPieces([int? id]) {
    for (final i in id == null ? _pieces.keys.toList() : [id]) {
      for (final img in _pieces.remove(i) ?? const <ui.Image?>[]) {
        img?.dispose();
      }
    }
  }

  bool bakeDue = false;
  Timer? _bakeTimer;

  Object? _warmKey;

  /// Same view for 350 ms: time to build the bitmap while nothing moves.
  void warm(Object key) {
    if (_warmKey != key) {
      _warmKey = key;
      _bakeTimer?.cancel();
      bakeDue = false;
    }
    scheduleBake(350);
  }

  bool warmReady(Object key) => bakeDue && _warmKey == key;

  /// Ask for a repaint once the pen has rested, to merge new strokes into the bitmap.
  void scheduleBake([int ms = 900]) {
    if (bakeDue || (_bakeTimer?.isActive ?? false)) return;
    _bakeTimer = Timer(Duration(milliseconds: ms), () {
      bakeDue = true;
      notifyListeners();
    });
  }

  bool _disposed = false, _nudged = false;

  /// Another frame, to go on with the tiles left out of this one.
  void nudge() {
    if (_nudged) return;
    _nudged = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _nudged = false;
      if (!_disposed) notifyListeners();
    });
  }

  void cancelBake() {
    _bakeTimer?.cancel();
    bakeDue = false;
  }

  void clearLive() {
    cancelBake();
    dropPieces();
    _drop(liveTiles);
    _dropPatches(patches);
    patchPixels = 0;
    liveWhole = false;
    staleSpots.clear();
    staleAdded = null;
    staleSince.clear();
    _sheet?.dispose();
    _sheet = null;
    livePage = null;
    liveKey = null;
    liveRegion = null;
  }

  /// Snapshot creation threw once (no toImageSync on this backend): stay on vector.
  void markBroken() {
    _broken = true;
    _zooming = false;
  }

  /// Call once per paint. True while the zoom is moving (until [settle]
  /// after the last change); a different page resets the tracking.
  bool track(double zoom, Object page) {
    if (_broken) return false;
    if (!identical(page, _lastPage)) {
      _lastPage = page;
      _zooming = false;
      _timer?.cancel();
    } else if (_lastZoom != null && zoom != _lastZoom) {
      _zooming = true;
      _timer?.cancel();
      _timer = Timer(settle, () {
        _zooming = false;
        notifyListeners();
      });
    }
    _lastZoom = zoom;
    return _zooming;
  }

  /// Forgets what does not show exactly [page] with [content].
  void keepOnly(Object page, Object content) {
    if (!identical(cellPage, page) || _cellContent != content) {
      _drop(cells);
      cellPage = null;
    }
    if (!identical(_backPage, page) || _backContent != content) clearBack();
  }

  /// The live tiles become what the moving view is made of.
  void liveToBack() {
    clearBack();
    back.addAll(liveTiles);
    backPatches.addAll(patches);
    patches.clear();
    _backPage = livePage;
    _backContent = liveKey?.$1;
    backK = liveKey?.$2 ?? 1;
    backRegion = liveRegion;
    liveTiles.clear();
    clearLive();
  }

  void clearBack() {
    _drop(back);
    _dropPatches(backPatches);
    _backPage = null;
  }

  void storeCell(int id, ui.Image image, Object page, Object content) {
    cellPage = page;
    _cellContent = content;
    cells[id] = image;
  }

  static void _dropPatches(Map<int, List<TilePatch>> all) {
    for (final id in all.keys.toList()) {
      dropPatchesOf(all, id);
    }
  }

  static void dropPatchesOf(Map<int, List<TilePatch>> all, int id) {
    for (final p in all.remove(id) ?? const <TilePatch>[]) {
      p.image.dispose();
    }
  }

  static void _drop(Map<int, ui.Image> images) {
    for (final i in images.values) {
      i.dispose();
    }
    images.clear();
  }

  /// Back from the background: a phone's GPU may have lost the bitmaps.
  void refresh() {
    clear();
    notifyListeners();
  }

  void clear() {
    clearLive();
    clearBack();
    _drop(cells);
    cellPage = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _bakeTimer?.cancel();
    clear();
    super.dispose();
  }
}
