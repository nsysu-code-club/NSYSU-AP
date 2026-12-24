import 'package:ap_common/ap_common.dart';
import 'package:flutter/foundation.dart';

/// Logout awaits cache cleanup, so login and study writes use separate queues.
class PreferenceWriteQueue {
  Future<void>? _pending;

  Future<void> call(AsyncCallback action) {
    final Future<void> result = (_pending ?? Future<void>.value()).then(
      (_) => action(),
    );
    final Future<void> tail = result.catchError((Object error) {
      debugPrint('Preference write failed: ${error.runtimeType}');
    });
    _pending = tail;
    tail.then((_) {
      if (identical(_pending, tail)) _pending = null;
    });
    return result;
  }
}

/// Checks the platform's write result before reporting a preference saved.
class PreferenceWrites {
  const PreferenceWrites(this.prefs);

  final PreferenceUtil prefs;

  // Rejected writes reload preferences, so finish all removals sequentially.
  static Future<void> cleanup(Iterable<AsyncCallback> steps) async {
    Object? failure;
    for (final AsyncCallback step in steps) {
      try {
        await step();
      } catch (error) {
        failure ??= error;
      }
    }
    if (failure != null) throw failure;
  }

  Future<void> setBool(String key, bool value) async {
    if (prefs is ApPreferenceUtil) {
      await _durableWrite(() => ApPreferenceUtil.prefs?.setBool(key, value));
    } else {
      await prefs.setBool(key, value);
      if (prefs.getBool(key, !value) != value) {
        throw StateError('Preference write failed');
      }
    }
  }

  Future<void> setString(String key, String value) async {
    if (prefs is ApPreferenceUtil) {
      await _durableWrite(() => ApPreferenceUtil.prefs?.setString(key, value));
    } else {
      await prefs.setString(key, value);
    }
    if (!prefs.getKeys().contains(key) || prefs.getString(key, '') != value) {
      throw StateError('Preference write failed');
    }
  }

  Future<void> setStringSecurity(String key, String value) async {
    if (prefs is ApPreferenceUtil) {
      // Keep ApPreferenceUtil's encrypted format and check the native result.
      final String encrypted = ApPreferenceUtil.encrypter
          .encrypt(value, iv: ApPreferenceUtil.iv)
          .base64;
      await setString(key, encrypted);
    } else {
      await prefs.setStringSecurity(key, value);
      if (prefs.getStringSecurity(key, '') != value) {
        throw StateError('Preference write failed');
      }
    }
  }

  Future<void> remove(String key, {bool allowMissing = true}) async {
    if (prefs is ApPreferenceUtil) {
      await _durableWrite(
        () => prefs.remove(key),
        missingKey: allowMissing ? key : null,
      );
    } else {
      final bool? removed = await prefs.remove(key);
      if ((removed != true && !allowMissing) || prefs.getKeys().contains(key)) {
        throw StateError('Preference cleanup failed');
      }
    }
  }

  // ApPreferenceUtil discards the platform write result. SharedPreferences
  // mutates its in-memory view before persistence; refresh it on failure.
  static Future<void> _durableWrite(
    Future<bool>? Function() write, {
    String? missingKey,
  }) async {
    try {
      if (await write() == true) return;
    } catch (_) {
      await ApPreferenceUtil.prefs?.reload();
      rethrow;
    }
    await ApPreferenceUtil.prefs?.reload();
    if (missingKey != null &&
        ApPreferenceUtil.prefs?.containsKey(missingKey) == false) {
      return;
    }
    throw StateError('Preference write failed');
  }
}
