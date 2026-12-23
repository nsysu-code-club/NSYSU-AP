import 'package:ap_common/ap_common.dart';
import 'package:ap_common_plugin/ap_common_plugin.dart';
import 'package:flutter/foundation.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/utils/course_time_config.dart';
import 'package:nsysu_ap/utils/preference_writes.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/utils/utils.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart' show SelcrsHelper;

class _Refresh {
  _Refresh(this.client, this.attempt);

  final SelcrsHelper client;
  final int attempt;
  String? previousSemester;
  final List<bool Function()> readers = <bool Function()>[];
  late final Future<CourseData?> result;
}

/// One verified account at a time. Custom courses belong to the device.
class AccountCourseCache {
  static const String _prefix = ApConstants.packageName;
  static final PreferenceWriteQueue _enqueue = PreferenceWriteQueue();

  static String get currentSemester => PreferenceUtil.instance.getString(
    ApConstants.currentSemesterCode,
    ApConstants.semesterLatest,
  );

  static const String _preview = '$_prefix.study_preview.';
  static String? _refreshedSemester;
  static bool refreshedSince(int revision, String semester) =>
      changes.value != revision && _refreshedSemester == semester;
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);
  static final Map<String, _Refresh> _requests = <String, _Refresh>{};

  static Future<CourseData?> refreshToday(SchoolLoginSession session) {
    final String term = PreferenceUtil.instance.getString(
      Constants.defaultCourseSemesterCode,
      currentSemester,
    );
    return refresh(session, Utils.semesterCodeOrCurrent(term), isCurrent: null);
  }

  // A response may still be needed by Home after the timetable changes terms.
  static Future<CourseData?> refresh(
    SchoolLoginSession session,
    String semester, {
    required bool Function()? isCurrent,
  }) {
    final SelcrsHelper? client = session.authenticatedClient;
    if (client == null) return Future<CourseData?>.value();
    final int attempt = session.loginAttempt;
    final _Refresh? pending = _requests[semester];
    final _Refresh request =
        pending != null &&
            identical(pending.client, client) &&
            pending.attempt == attempt
        ? pending
        : _Refresh(client, attempt);
    if (isCurrent == null) {
      // Today's schedule remains relevant even when the route closes.
      request.previousSemester ??= currentSemester;
    } else {
      request.readers.add(isCurrent);
    }
    if (identical(request, pending)) return request.result;
    _requests[semester] = request;
    bool current() =>
        identical(_requests[semester], request) &&
        session.isCurrentAttempt(attempt) &&
        identical(session.authenticatedClient, client) &&
        (request.previousSemester != null ||
            request.readers.any((bool Function() valid) => valid()));

    Future<CourseData?> fetch() async {
      try {
        final ApiResult<CourseData> result = await client.getCourseData(
          username: session.account,
          timeCodeConfig: courseTimeConfig(),
          semester: semester,
        );
        if (!current() || result is! ApiSuccess<CourseData>) return null;
        final CourseData data = result.data;
        if (semester != currentSemester &&
            request.previousSemester == currentSemester) {
          await PreferenceUtil.instance.setString(
            ApConstants.currentSemesterCode,
            semester,
          );
        }
        await save(
          semester: semester,
          official: data,
          displayed: data.mergeCustom(loadCustom(semester).courses),
          isCurrent: current,
        );
        return current() ? data : null;
      } catch (error) {
        debugPrint('Timetable refresh failed: ${error.runtimeType}');
        return null;
      } finally {
        if (identical(_requests[semester], request)) _requests.remove(semester);
      }
    }

    return request.result = fetch();
  }

  static T? _read<T>(String name, T Function(String) decode) {
    try {
      final String raw = PreferenceUtil.instance.getStringSecurity(
        '$_preview$name',
        '',
      );
      return raw.isEmpty ? null : decode(raw);
    } catch (_) {
      // Invalid or unreadable data must not prevent an online refresh.
      return null;
    }
  }

  static Future<void> _store(String name, String raw) async {
    try {
      await PreferenceWrites(
        PreferenceUtil.instance,
      ).setStringSecurity('$_preview$name', raw);
    } catch (error) {
      debugPrint('Study cache unavailable: ${error.runtimeType}');
    }
  }

  static SemesterData? _semesters(String name) {
    final SemesterData? data = _read(name, SemesterData.fromRawJson);
    if (data == null ||
        data.data.isEmpty ||
        data.currentIndex < 0 ||
        data.currentIndex >= data.data.length) {
      return null;
    }
    return data;
  }

  static SemesterData? loadSemesters() => _semesters('course_terms');

  static Future<void> saveSemesters(SemesterData data) =>
      _enqueue(() => _store('course_terms', data.toRawJson()));

  static SemesterData? loadScoreSemesters() => _semesters('score_terms');

  static Future<void> saveScoreSemesters(SemesterData data) =>
      _enqueue(() => _store('score_terms', data.toRawJson()));

  static ScoreData? loadScore(String semester) =>
      _read('score_$semester', ScoreData.fromRawJson);

  static Future<void> saveScore(String semester, ScoreData data) =>
      _enqueue(() => _store('score_$semester', data.toRawJson()));

  static CourseData? loadCourse(String semester) {
    try {
      return CourseData.load(semester);
    } catch (_) {
      return null;
    }
  }

  static CustomCourseData loadCustom(String semester) {
    try {
      return CustomCourseData.load(semester);
    } catch (_) {
      return CustomCourseData(tag: semester);
    }
  }

  static CourseData? loadCurrent() {
    final String semester = currentSemester;
    return loadCourse(semester)?.mergeCustom(loadCustom(semester).courses);
  }

  static Future<void> save({
    required String semester,
    CourseData? official,
    required CourseData displayed,
    required bool Function() isCurrent,
  }) => _enqueue(() async {
    if (!isCurrent()) return;
    if (official != null) {
      await PreferenceUtil.instance.setString(
        '$_prefix.course_data_$semester',
        official.toRawJson(),
      );
    }
    if (semester != currentSemester || !isCurrent()) return;
    _refreshedSemester = official == null ? null : semester;
    changes.value++;
    try {
      if (displayed.courses.isEmpty) {
        await ApCommonPlugin.clearCourseWidget();
      } else {
        await ApCommonPlugin.updateCourseWidget(displayed);
      }
    } catch (error) {
      debugPrint('Course widget unavailable: ${error.runtimeType}');
    }
  });

  // Keep device settings and custom_course_data_<semester> intact.
  static bool _isAccountData(String key) =>
      key.startsWith(_preview) ||
      key == '${_prefix}semester_data' ||
      const <String>{
        Constants.prefCourseData,
        Constants.prefScoreData,
        Constants.prefUserInfo,
        Constants.prefLeaveData,
        Constants.prefSemesterData,
        Constants.prefCourseNotifyData,
        Constants.prefCourseVibrateData,
        Constants.prefBusReservationsData,
        Constants.prefBusNotifyData,
      }.contains(key) ||
      key.startsWith('$_prefix.course_data_') ||
      key.startsWith('$_prefix.score_data_') ||
      key.startsWith('$_prefix.course_notify_data_') ||
      key.startsWith('$_prefix.course_invisible_') ||
      key.startsWith('$_prefix.course_preferred_visible_');

  static Future<void> clear(NotificationUtil notifications) =>
      _enqueue(() async {
        _requests.clear();
        _refreshedSemester = null;
        await Future.wait<void>(<Future<void>>[
          ApCommonPlugin.clearCourseWidget(),
          if (notifications.isSupport) notifications.cancelAll(),
          _clearPreferences(),
        ]);
      });

  static Future<void> _clearPreferences() {
    final PreferenceUtil prefs = PreferenceUtil.instance;
    final PreferenceWrites store = PreferenceWrites(prefs);
    return PreferenceWrites.cleanup(<AsyncCallback>[
      for (final String key in prefs.getKeys().where(_isAccountData))
        () => store.remove(key, allowMissing: false),
    ]);
  }
}
