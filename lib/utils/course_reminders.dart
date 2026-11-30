import 'package:ap_common/ap_common.dart';
import 'package:flutter/widgets.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';
import 'package:nsysu_ap/utils/preference_writes.dart';

class CourseReminders {
  static const String _prefix =
      '${ApConstants.packageName}.course_notify_data_';
  static const String _lastId =
      '${ApConstants.packageName}.last_course_alarm_id';

  static Future<void> clearAll(NotificationUtil notifications) =>
      AccountCourseCache.clearAllNotifications(notifications);

  /// The school app used positive IDs before account-specific timetables.
  /// Reserve each new negative ID once per installation, even if scheduling
  /// fails. The native plugin accepts signed 32-bit integers.
  static Future<int> _reserveId(PreferenceUtil prefs) async {
    final int last = prefs.getInt(_lastId, 0);
    if (last > 0 || last <= -0x80000000) {
      throw StateError('Invalid or exhausted course notification counter');
    }
    await PreferenceWrites.setInt(prefs, _lastId, last - 1);
    return last - 1;
  }

  static Future<void> setEnabled({
    required BuildContext context,
    required String tag,
    required CourseNotify slot,
    required bool enabled,
    required bool Function() isCurrent,
  }) => AccountCourseCache.runExclusive(() async {
    if (!context.mounted || !isCurrent()) return;
    final PreferenceUtil prefs = PreferenceUtil.instance;
    final NotificationUtil notifications = NotificationUtil.instance;
    final CourseNotifyData stored = CourseNotifyData.load(tag);
    final CourseNotify? existing = stored.getByCode(
      slot.code,
      slot.startTime,
      slot.weekday,
    );
    if (enabled) {
      if (existing != null) return;
      final int id = await _reserveId(prefs);
      if (!context.mounted || !isCurrent()) return;
      final CourseNotify reminder = slot.copyWith(id: id);
      final CourseNotifyData updated = stored.copyWith(
        data: <CourseNotify>[...stored.data, reminder],
      );
      // Save ownership before starting the native operation. A failed
      // schedule can be retried from the same course slot.
      await PreferenceWrites.setString(
        prefs,
        '$_prefix$tag',
        updated.toRawJson(),
      );
      try {
        if (context.mounted && isCurrent()) {
          await notifications.scheduleCourseNotify(
            context: context,
            courseNotify: reminder,
            weekday: reminder.weekday,
          );
          return;
        }
      } catch (_) {
        // The native call might have installed the alarm before reporting
        // failure. Keep its ownership record if even cancellation fails.
        await notifications.cancelNotify(id: id);
        await PreferenceWrites.setString(
          prefs,
          '$_prefix$tag',
          stored.toRawJson(),
        );
        rethrow;
      }
      await PreferenceWrites.setString(
        prefs,
        '$_prefix$tag',
        stored.toRawJson(),
      );
    } else {
      if (existing == null) return;
      if (existing.id != slot.id) throw StateError('Course reminder changed');
      if (slot.id >= 0) {
        // Older versions could reuse one native ID across semesters. A
        // single cancellation must have an unambiguous owner.
        final int owners = prefs
            .getKeys()
            .where((String key) => key.startsWith(_prefix))
            .expand(
              (String key) =>
                  CourseNotifyData.load(key.substring(_prefix.length)).data,
            )
            .where((CourseNotify item) => item.id == slot.id)
            .length;
        if (owners != 1) throw StateError('Ambiguous legacy course reminder');
      }
      await notifications.cancelNotify(id: existing.id);
      final CourseNotifyData updated = stored.copyWith(
        data: stored.data
            .where((CourseNotify item) => item != existing)
            .toList(),
      );
      await PreferenceWrites.setString(
        prefs,
        '$_prefix$tag',
        updated.toRawJson(),
      );
    }
  });
}
