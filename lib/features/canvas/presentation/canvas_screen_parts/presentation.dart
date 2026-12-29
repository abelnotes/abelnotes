part of '../canvas_screen.dart';

extension _CanvasScreenPresentation on _CanvasScreenState {
  void _enterPresentationMode() {
    final current = ref.read(canvasProvider)?.currentTool;
    _set(() {
      _presentationMode = true;
      _toolBeforePresentation = current;
    });
    if (current != CanvasTool.laser) {
      ref.read(canvasProvider.notifier).setTool(CanvasTool.laser);
    }
    // Mobile bars hide only here: immersive while writing made Android ask
    // "Viewing full screen" on a first stroke. Desktop goes through our own
    // runner channel (see DesktopWindow for why not a plugin).
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _fullScreenBefore = DesktopWindow.setFullScreen(true);
  }

  void _exitPresentationMode() {
    final restore = _toolBeforePresentation;
    _set(() {
      _presentationMode = false;
      _toolBeforePresentation = null;
    });
    if (restore != null) {
      ref.read(canvasProvider.notifier).setTool(restore);
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual,
        overlays: SystemUiOverlay.values);
    // Back to how it was: the user may have been in fullscreen already (F11).
    _fullScreenBefore.then((was) {
      if (!was) DesktopWindow.setFullScreen(false);
    });
  }
}
