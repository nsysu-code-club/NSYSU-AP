import 'dart:convert';

import 'package:ap_common/ap_common.dart';
import 'package:ap_common_plugin/ap_common_plugin.dart';
import 'package:crypto/crypto.dart';
import 'package:nsysu_ap/config/constants.dart';

/// Official timetables are disposable. Custom courses and their display and
/// notification settings use the same account tag but survive a logout.
class AccountCourseCache {
  static const String _coursePrefix = '${ApConstants.packageName}.course_data_';
  static const String _accountTag = 'account-v1.';
  static Future<void> _pending = Future<void>.value();

  static String tag(String account, String semester) {
    final String normalized = account.trim().toUpperCase();
    if (normalized.isEmpty) throw ArgumentError.value(account, 'account');
    return '$_accountTag${sha256.convert(utf8.encode(normalized))}.$semester';
  }

  static String get currentSemester => PreferenceUtil.instance.getString(
    ApConstants.currentSemesterCode,
    ApConstants.semesterLatest,
  );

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
  }) => _enqueue(() async {
    if (!isCurrent()) return;
    await PreferenceUtil.instance.setString(
      '$_coursePrefix${tag(account, semester)}',
      official.toRawJson(),
    );
    if (semester == currentSemester && isCurrent()) {
      await _showWidget(displayed);
    }
  });

  static Future<void> showCurrentWidget(
    CourseData? data, {
    required bool Function() isCurrent,
  }) => _enqueue(() async {
    if (isCurrent()) await _showWidget(data);
  });

  static Future<void> _showWidget(CourseData? data) =>
      data == null || data.courses.isEmpty
      ? ApCommonPlugin.clearCourseWidget()
      : ApCommonPlugin.updateCourseWidget(data);

  static Future<void> logout(String account) => _enqueue(() async {
    final PreferenceUtil preferences = PreferenceUtil.instance;
    final String? owned = account.isEmpty
        ? null
        : '$_coursePrefix${tag(account, '')}';
    try {
      for (final String key in preferences.getKeys().toList()) {
        final bool unowned =
            key.startsWith(_coursePrefix) &&
            !key.startsWith('$_coursePrefix$_accountTag');
        if (key == Constants.prefCourseData ||
            unowned ||
            (owned != null && key.startsWith(owned))) {
          await preferences.remove(key);
        }
      }
    } finally {
      await ApCommonPlugin.clearCourseWidget();
    }
  });

  static Future<void> _enqueue(Future<void> Function() operation) {
    final Future<void> result = _pending.then((_) => operation());
    _pending = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}
