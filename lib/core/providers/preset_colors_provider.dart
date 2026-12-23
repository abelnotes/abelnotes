import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User-customizable preset color palette shown in the toolbar.
///
/// - Tap a slot  → select that color as the active tool color (toolbar-side)
/// - Long-press a slot → swap out with a different color via the picker UI
/// - Move L / Move R → reorder slots without drag gestures (reliable on
///   iPad stylus where long-press + drag would conflict)
///
/// Persisted to SharedPreferences under the key [_prefsKey].
class PresetColorsNotifier extends StateNotifier<List<int>> {
  static const _prefsKey = 'toolbar_preset_colors_v1';
  static const defaults = <int>[
    0xFF000000, // black
    0xFF1565C0, // deep blue
    0xFFC62828, // red
    0xFFFFFFFF, // white
    0xFFFF9800, // orange
    0xFF2E7D32, // green
    // second row
    0xFF6A1B9A, // purple
    0xFFD81B60, // pink
    0xFF00897B, // teal
    0xFF6D4C41, // brown
    0xFF757575, // grey
    0xFFFBC02D, // yellow
  ];

  /// Slots per row in the pen panel.
  static const perRow = 6;

  PresetColorsNotifier() : super(defaults) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final list = (jsonDecode(raw) as List).cast<int>();
      state = withDefaults(list);
    } catch (_) {}
  }

  /// A saved palette padded with the defaults of the slots it lacks (one
  /// saved before the second row existed keeps its colors).
  static List<int> withDefaults(List<int> saved) => [
        for (var i = 0; i < defaults.length; i++)
          i < saved.length ? saved[i] : defaults[i],
      ];

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(state));
    } catch (_) {}
  }

  /// Replace slot [index] with a new color.
  void setColor(int index, int color) {
    if (index < 0 || index >= state.length) return;
    final next = List<int>.from(state);
    next[index] = color;
    state = next;
    _persist();
  }

  /// Swap two slot positions.
  void swap(int a, int b) {
    if (a < 0 || a >= state.length) return;
    if (b < 0 || b >= state.length) return;
    if (a == b) return;
    final next = List<int>.from(state);
    final tmp = next[a];
    next[a] = next[b];
    next[b] = tmp;
    state = next;
    _persist();
  }
}

final presetColorsProvider =
    StateNotifierProvider<PresetColorsNotifier, List<int>>((ref) {
  return PresetColorsNotifier();
});

/// Colours picked outside the palette, newest first: the custom picker's
/// choices stay one tap away instead of being lost on the next pick.
/// Palette colours are never listed (they already have a slot).
class RecentColorsNotifier extends StateNotifier<List<int>> {
  static const _prefsKey = 'recent_colors_v1';
  static const max = 6;

  RecentColorsNotifier() : super(const []) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      state = (jsonDecode(raw) as List).cast<int>().take(max).toList();
    } catch (_) {}
  }

  /// Notes [color] as used; [palette] colours are skipped.
  void use(int color, List<int> palette) {
    if (palette.contains(color)) return;
    if (state.isNotEmpty && state.first == color) return;
    state = recentWith(state, color);
    SharedPreferences.getInstance()
        .then((p) => p.setString(_prefsKey, jsonEncode(state)))
        .catchError((_) => false);
  }

  /// [list] with [color] moved (or added) to the front, at most [max].
  static List<int> recentWith(List<int> list, int color) =>
      [color, ...list.where((c) => c != color)].take(max).toList();
}

final recentColorsProvider =
    StateNotifierProvider<RecentColorsNotifier, List<int>>(
        (ref) => RecentColorsNotifier());
