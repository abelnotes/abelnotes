part of '../canvas_provider.dart';

extension CanvasSaveOps on CanvasNotifier {
  /// Zooms by [factor] around the viewport centre (Ctrl + / Ctrl −).
  void zoomBy(double factor) {
    final s = _core.state;
    final vp = _viewportSize;
    if (s == null || vp == null) return;
    final z = (s.zoom * factor).clamp(0.25, 5.0);
    final c = Offset(vp.width / 2, vp.height / 2);
    setZoomAndPan(z, c - (c - s.panOffset) * (z / s.zoom));
  }

  void resetZoom() {
    if (_core.state == null) return;
    if (_core.state!.isScratch) {
      fitToContent();
      return;
    }
    final z = defaultZoom();
    _bumpInteract();
    _core.state = _core.state!.copyWith(zoom: z, panOffset: centeredPanOffset(z));
  }

  /// Double-tap: from the default view (page width, centred) zoom in; from
  /// anywhere else go back to it, which also brings a lost page back.
  void toggleDefaultZoom() {
    final s = _core.state;
    if (s == null) return;
    final z = defaultZoom();
    final home = centeredPanOffset(s.zoom);
    final atDefault =
        (s.zoom - z).abs() < z * 0.05 && (s.panOffset.dx - home.dx).abs() < 8;
    if (s.isScratch || !atDefault) {
      resetZoom();
      return;
    }
    final zoomed = (z * 2).clamp(0.3, 5.0).toDouble();
    _bumpInteract();
    _core.state = s.copyWith(zoom: zoomed, panOffset: centeredPanOffset(zoomed));
  }

  /// Pulls a page that was dragged or zoomed almost out of view back into it.
  /// Moving past an edge is free while a quarter of the page stays visible.
  void settlePan() {
    final s = _core.state;
    final vp = _viewportSize;
    final page = s?.currentPage;
    if (s == null || vp == null || page == null || s.isScratch) return;
    final pan =
        CanvasNotifier.settledPan(vp, Size(page.width, page.height), s.zoom, s.panOffset);
    if (pan != s.panOffset) {
      _bumpInteract();
      _core.state = s.copyWith(panOffset: pan);
    }
  }

  double _zoomFor(PageData? page) {
    final vp = _viewportSize;
    if (vp == null || page == null) return 2.0;
    return CanvasNotifier.fitWidthZoom(vp, Size(page.width, page.height));
  }

  /// Puts the notebook on disk now, e.g. before the OS may kill the app.
  Future<bool> persistLocalNow() =>
      _core.state == null ? Future<bool>.value(false) : _save.persistLocal();

  /// Drains the pending write queue and puts the notebook on disk, so a
  /// reader can see every edit made so far (package export under page
  /// residency reads the store, not the state).
  Future<void> flushLocal() async {
    if (_core.state == null) return;
    await _save.awaitWriteQueue();
    await _save.persistLocal();
  }

  /// The user chose to leave without what could not be saved: closing must
  /// neither write nor upload it.
  void discardUnsavedEdits() {
    if (_core.state == null) return;
    _save.discard();
    _core.state = _core.state!.copyWith(isDirty: false);
  }

  /// Drops the cached answer after the user changes the setting.
  void forgetLocalOnly(String notebookId) {
    _records.forgetLocalOnly(notebookId);
    final st = _core.state;
    if (st != null && st.metadata.id == notebookId) {
      unawaited(_records.isLocalOnly(notebookId).then((v) => keptLocal.value =
          v || (_ref.read(syncServiceProvider)?.isOffline ?? true)));
    }
  }
}
