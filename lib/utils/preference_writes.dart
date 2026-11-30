import 'package:ap_common/ap_common.dart';
import 'package:flutter/foundation.dart';

/// Checks the platform's write result before reporting a preference saved.
class PreferenceWrites {
  static Future<void> setBool(
    PreferenceUtil prefs,
    String key,
    bool value,
  ) async {
    if (prefs is ApPreferenceUtil) {
      await _durableWrite(() => ApPreferenceUtil.prefs?.setBool(key, value));
    } else {
      await prefs.setBool(key, value);
      if (prefs.getBool(key, !value) != value) {
        throw StateError('Preference write failed');
      }
    }
  }

  static Future<void> setString(
    PreferenceUtil prefs,
    String key,
    String value,
  ) async {
    if (prefs is ApPreferenceUtil) {
      await _durableWrite(() => ApPreferenceUtil.prefs?.setString(key, value));
    } else {
      await prefs.setString(key, value);
    }
    if (!prefs.getKeys().contains(key) || prefs.getString(key, '') != value) {
      throw StateError('Preference write failed');
    }
  }

  static Future<void> setStringSecurity(
    PreferenceUtil prefs,
    String key,
    String value,
  ) async {
    if (prefs is ApPreferenceUtil) {
      // Keep ApPreferenceUtil's encrypted format and check the native result.
      final String encrypted = ApPreferenceUtil.encrypter
          .encrypt(value, iv: ApPreferenceUtil.iv)
          .base64;
      await setString(prefs, key, encrypted);
    } else {
      await prefs.setStringSecurity(key, value);
      if (prefs.getStringSecurity(key, '') != value) {
        throw StateError('Preference write failed');
      }
    }
  }

  static Future<void> setInt(
    PreferenceUtil prefs,
    String key,
    int value,
  ) async {
    if (prefs is ApPreferenceUtil) {
      await _durableWrite(() => ApPreferenceUtil.prefs?.setInt(key, value));
    } else {
      await prefs.setInt(key, value);
    }
    if (prefs.getInt(key, value ^ 1) != value) {
      throw StateError('Preference write failed');
    }
  }

  static Future<void> setStringList(
    PreferenceUtil prefs,
    String key,
    List<String> value,
  ) async {
    if (prefs is ApPreferenceUtil) {
      await _durableWrite(
        () => ApPreferenceUtil.prefs?.setStringList(key, value),
      );
    } else {
      await prefs.setStringList(key, value);
    }
    if (!prefs.getKeys().contains(key) ||
        !listEquals(prefs.getStringList(key, const <String>[]), value)) {
      throw StateError('Preference list write failed');
    }
  }

  static Future<void> remove(
    PreferenceUtil prefs,
    String key, {
    bool allowMissing = false,
  }) async {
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
