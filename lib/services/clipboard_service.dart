import 'dart:async';

import 'package:flutter/services.dart';

class ClipboardService {
  static Timer? _clearTimer;

  static Future<String> copyWithAutoClear(
    String text, {
    Duration delay = const Duration(seconds: 30),
  }) async {
    _clearTimer?.cancel();
    await Clipboard.setData(ClipboardData(text: text));

    _clearTimer = Timer(delay, () {
      Clipboard.setData(const ClipboardData(text: ''));
    });

    return 'Copied. Clipboard clears in ${delay.inSeconds}s';
  }

  static void cancelTimer() {
    _clearTimer?.cancel();
    _clearTimer = null;
  }
}
