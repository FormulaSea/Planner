import 'dart:convert';

import 'package:flutter/services.dart';

/// The native side of the Now Bar and the widgets. Taps made there wait in a list
/// until the app takes them.
class LiveBridge {
  static const _ch = MethodChannel('planner/live');

  static Future<List<Map<String, dynamic>>> takeActions() async {
    try {
      final raw = await _ch.invokeMethod<String>('take');
      if (raw == null || raw.isEmpty) return const [];
      return [for (final a in jsonDecode(raw) as List) Map<String, dynamic>.from(a as Map)];
    } catch (_) {
      return const [];
    }
  }

  /// Calls [then] when something is tapped there while the app is open.
  static void listen(void Function() then) => _ch.setMethodCallHandler((call) async {
        if (call.method == 'changed') then();
      });

  /// Redraws the Now Bar card from the last snapshot.
  static Future<void> refresh() async {
    try {
      await _ch.invokeMethod<void>('refresh');
    } catch (_) {}
  }
}
