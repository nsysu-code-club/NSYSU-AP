import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:nsysu_ap/utils/course_reminders.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';

/// The course page offers its taught slots. Settings offers existing reminders
/// for removal, including ones that no longer appear on the current timetable.
Future<void> showCourseReminderPicker(
  BuildContext context, {
  required SchoolLoginSession session,
  required String tag,
  required bool Function() isCurrent,
  CourseData? timetable,
}) async {
  if (!NotificationUtil.instance.isSupport) {
    UiUtil.instance.showToast(context, ap.platformError);
    return;
  }
  if (!isCurrent()) {
    UiUtil.instance.showToast(context, ap.notLogin);
    return;
  }
  try {
    final CourseNotifyData saved = CourseNotifyData.load(tag);
    final Map<(String?, int, String), CourseNotify> slots =
        <(String?, int, String), CourseNotify>{
          for (final CourseNotify item in saved.data)
            (item.code, item.weekday, item.startTime): item,
        };
    if (timetable != null) {
      for (final Course course in timetable.courses) {
        for (final SectionTime section in course.times) {
          if (section.index < 0 ||
              section.index >= timetable.timeCodes.length ||
              section.weekday < DateTime.monday ||
              section.weekday > DateTime.sunday) {
            continue;
          }
          final TimeCode time = timetable.timeCodes[section.index];
          slots.putIfAbsent(
            (course.code, section.weekday, time.startTime),
            () => CourseNotify.fromCourse(
              id: 0,
              course: course,
              weekday: section.weekday,
              timeCode: time,
            ),
          );
        }
      }
    }
    final List<CourseNotify> choices =
        slots.values
            .where(
              (CourseNotify item) =>
                  item.weekday >= DateTime.monday &&
                  item.weekday <= DateTime.sunday,
            )
            .toList()
          ..sort((CourseNotify a, CourseNotify b) {
            final int day = a.weekday.compareTo(b.weekday);
            return day != 0 ? day : a.startTime.compareTo(b.startTime);
          });
    if (choices.isEmpty) {
      UiUtil.instance.showToast(context, ap.courseNotifyEmpty);
      return;
    }
    final CourseNotify? selected = await showDialog<CourseNotify>(
      context: context,
      builder: (BuildContext dialog) => ListenableBuilder(
        listenable: session,
        builder: (_, _) => SimpleDialog(
          title: Text(ap.courseNotify),
          children: <Widget>[
            if (!isCurrent())
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog),
                child: Text(ap.notLogin),
              )
            else
              for (final CourseNotify slot in choices)
                CheckboxListTile(
                  value:
                      saved.getByCode(
                        slot.code,
                        slot.startTime,
                        slot.weekday,
                      ) !=
                      null,
                  title: Text(slot.title ?? ''),
                  subtitle: Text(
                    '${ap.weekdaysCourse[slot.weekdayIndex]} ${slot.startTime}',
                  ),
                  onChanged: (_) => Navigator.pop(dialog, slot),
                ),
          ],
        ),
      ),
    );
    if (!context.mounted || selected == null || !isCurrent()) return;
    final bool enable =
        saved.getByCode(selected.code, selected.startTime, selected.weekday) ==
        null;
    await CourseReminders.setEnabled(
      context: context,
      tag: tag,
      slot: selected,
      enabled: enable,
      isCurrent: isCurrent,
    );
    if (!context.mounted || !isCurrent()) return;
    UiUtil.instance.showToast(
      context,
      enable ? ap.courseNotifyHint : ap.cancelNotifySuccess,
    );
  } catch (_) {
    if (context.mounted && isCurrent()) {
      UiUtil.instance.showToast(context, ap.somethingError);
    }
  }
}
