import 'dart:convert';

import 'package:ap_common/ap_common.dart';
import 'package:ap_common_plugin/ap_common_plugin.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:nsysu_ap/utils/legacy_course_adoption.dart';
import 'package:nsysu_ap/utils/preference_writes.dart';

class CourseCacheUpdate {
  const CourseCacheUpdate(this.tag, this.isLatest);

  final String tag;
  final bool Function() isLatest;
}

/// Official timetables are disposable. Custom courses and their display and
/// notification settings use the same account tag but survive a logout.
class AccountCourseCache {
  static const String _coursePrefix = '${ApConstants.packageName}.course_data_';
  static const String _notifyPrefix =
      '${ApConstants.packageName}.course_notify_data_';
  static const String _accountTag = 'account-v1.';
  static Future<void>? _pending;
  static final Map<String, Object> _requests = <String, Object>{};
  static final ValueNotifier<CourseCacheUpdate?> _changes =
      ValueNotifier<CourseCacheUpdate?>(null);

  static ValueListenable<CourseCacheUpdate?> get changes => _changes;

  /// Routes requesting the same account and semester share the latest request.
  static bool Function() beginRefresh(String account, String semester) {
    final String key = tag(account, semester);
    _requests[key] = Object();
    return _track(key);
  }

  static bool Function() _track(String key) {
    final Object? request = _requests[key];
    return () => identical(_requests[key], request);
  }

  static String tag(String account, String semester) {
    final String normalized = account.trim().toUpperCase();
    if (normalized.isEmpty) throw ArgumentError.value(account, 'account');
    return '$_accountTag${sha256.convert(utf8.encode(normalized))}.$semester';
  }

  static String get currentSemester => PreferenceUtil.instance.getString(
    ApConstants.currentSemesterCode,
    ApConstants.semesterLatest,
  );

  /// Claims pre-account course rows once, after school authentication.
  static Future<void> adoptLegacy(String account) {
    final String owner = tag(account, '');
    return runExclusive(
      () => LegacyCourseAdoption.run(PreferenceUtil.instance, owner),
    );
  }

  static CourseData? loadCurrent(String account) {
    final String currentTag = tag(account, currentSemester);
    try {
      final CourseData? official = CourseData.load(currentTag);
      return official?.mergeCustom(CustomCourseData.load(currentTag).courses);
    } catch (error) {
      // A stored value may be valid JSON with fields of the wrong type.
      if (error is FormatException || error is TypeError) return null;
      rethrow;
    }
  }

  /// The native widget is device-wide. Serialize its writes with logout so a
  /// delayed platform or preferences write cannot restore a previous account.
  static Future<void> save({
    required String account,
    required String semester,
    required CourseData official,
    required CourseData displayed,
    required bool Function() isCurrent,
  }) => runExclusive(() async {
    if (!isCurrent()) return;
    final String key = tag(account, semester);
    await PreferenceUtil.instance.setString(
      '$_coursePrefix$key',
      official.toRawJson(),
    );
    if (!isCurrent()) return;
    _changes.value = CourseCacheUpdate(key, _track(key));
    if (semester == currentSemester) await _showWidget(displayed);
  });

  static Future<void> showCurrentWidget(
    CourseData? data, {
    required bool Function() isCurrent,
  }) => runExclusive(() async {
    if (isCurrent()) await _showWidget(data);
  });

  static Future<void> _showWidget(CourseData? data) =>
      data == null || data.courses.isEmpty
      ? ApCommonPlugin.clearCourseWidget()
      : ApCommonPlugin.updateCourseWidget(data);

  static Future<void> logout(String account) =>
      _clearOfficial(account, clearWidget: true);

  /// Retry a previous account's cleanup while another account may own the
  /// device-wide widget.
  static Future<void> clearOfficialForAccount(String account) =>
      _clearOfficial(account, clearWidget: false);

  static Future<void> _clearOfficial(
    String account, {
    required bool clearWidget,
  }) {
    final String? owner = account.trim().isEmpty ? null : tag(account, '');
    if (owner != null) {
      _requests.removeWhere((String key, _) => key.startsWith(owner));
    }
    return runExclusive(() async {
      try {
        if (owner == null) return;
        final bool ownsLegacy = LegacyCourseAdoption.hasPendingClaim(
          PreferenceUtil.instance,
          owner,
        );
        await _removeKeys(
          (String key) =>
              key.startsWith('$_coursePrefix$owner') ||
              (ownsLegacy && LegacyCourseAdoption.isLegacyOfficialKey(key)),
        );
      } finally {
        if (clearWidget) await ApCommonPlugin.clearCourseWidget();
      }
    });
  }

  /// OS notification IDs are device-wide, including reminders from older
  /// versions that used only a semester as their tag.
  static Future<void> clearAllNotifications(NotificationUtil notifications) =>
      runExclusive(() async {
        await notifications.cancelAll();
        await _removeKeys((String key) => key.startsWith(_notifyPrefix));
      });

  static Future<void> _removeKeys(bool Function(String) matches) async {
    final PreferenceUtil prefs = PreferenceUtil.instance;
    final List<String> keys = prefs.getKeys().where(matches).toList();
    // A rejected platform deletion refreshes the preference cache from disk.
    // Complete that reconciliation before mutating the next key.
    (Object, StackTrace)? failure;
    for (final String key in keys) {
      try {
        await PreferenceWrites.remove(prefs, key);
      } catch (error, stack) {
        failure ??= (error, stack);
      }
    }
    if (failure != null) Error.throwWithStackTrace(failure.$1, failure.$2);
  }

  /// Serializes migrations, course writes, reminders and logout.
  static Future<void> runExclusive(Future<void> Function() operation) {
    final Future<void> result = (_pending ?? Future<void>.value()).then(
      (_) => operation(),
    );
    late final Future<void> tail;
    void release() {
      if (identical(_pending, tail)) _pending = null;
    }

    tail = result.then<void>(
      (_) => release(),
      onError: (Object _) => release(),
    );
    _pending = tail;
    return result;
  }
}
