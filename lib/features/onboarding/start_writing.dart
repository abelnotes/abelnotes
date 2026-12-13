// "Start writing": the first notebook is created and its editor pushed from
// the welcome screen, which gives way to the library only once the editor
// covers it. Back from the editor then lands in the library, never seen
// flashing before the first page.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:abelnotes/core/providers/app_mode_provider.dart';
import 'package:abelnotes/core/providers/app_settings_provider.dart';
import 'package:abelnotes/core/providers/canvas_state.dart';
import 'package:abelnotes/core/providers/notebook_provider.dart';
import 'package:abelnotes/features/sync/sync_notices.dart';
import 'package:abelnotes/l10n/app_localizations.dart';
import 'package:abelnotes/ui/primitives/sync_badge.dart';
import 'package:abelnotes/ui/services/notebook_opener.dart';
import 'package:abelnotes/ui/theme/hw_theme.dart';

/// Lined A4 named for the user, opened at once; local-only until a cloud
/// is connected.
Future<void> startWriting(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final localMode = ref.read(localModeProvider.notifier);
  var entered = false;
  void enter() {
    if (entered) return;
    entered = true;
    localMode.enable();
  }

  try {
    final a4 = pageSizePresetSize(PageSizePreset.a4);
    final entry = await ref.read(notebookListProvider.notifier).createNotebook(
          title: l10n.libStarterNotebookTitle,
          paperType: 'lined',
          coverColor: HwTheme.cover1.toARGB32(),
          coverStyle: CoverStyle.auto.key,
          chapterTitle: l10n.quDefaultChapter,
          pageWidth: a4.width,
          pageHeight: a4.height,
        );
    if (!context.mounted) return;
    ref.read(appSettingsProvider.notifier).markOpened(entry.metadata.id);
    await openNotebookAndNavigate(context, ref, entry,
        onEditorPushed: (route) => whenCovered(route, enter));
  } catch (e) {
    messenger.showSnackBar(
        SnackBar(content: Text(l10n.libErrorCreate(syncErrorText(l10n, e)))));
  } finally {
    // Whatever happened, the welcome screen has done its job.
    enter();
  }
}

/// Runs [then] once [route] fully covers the screen (or is gone). Checked
/// after a frame: right after the push its animation still reads completed.
@visibleForTesting
void whenCovered(Route<Object?> route, VoidCallback then) {
  final a = route is ModalRoute ? route.animation : null;
  if (a == null) {
    then();
    return;
  }
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (a.isCompleted || a.isDismissed) {
      then();
      return;
    }
    void listener(AnimationStatus s) {
      if (s == AnimationStatus.completed || s == AnimationStatus.dismissed) {
        a.removeStatusListener(listener);
        then();
      }
    }

    a.addStatusListener(listener);
  });
}
