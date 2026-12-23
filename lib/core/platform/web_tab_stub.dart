import 'web_tab.dart';

/// Only browser tabs share one library store.
Future<void> holdWebLibrary(void Function(WebTabState state) onState) async {}

void takeWebLibrary() {}

void onWebLibraryAsked(
    {required Future<void> Function() save,
    required Future<void> Function() close}) {}
