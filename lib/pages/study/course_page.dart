import 'package:ap_common/ap_common.dart'
    hide AppLocale, AppLocaleUtils, LocaleSettings, TranslationProvider;
import 'package:ap_common_firebase/ap_common_firebase.dart';
import 'package:flutter/material.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/pages/study/semester_picker_config.dart';
import 'package:nsysu_ap/pages/study/study_page_state.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';
import 'package:nsysu_ap/utils/app_localizations.dart';
import 'package:nsysu_ap/utils/utils.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

class CoursePage extends StatefulWidget {
  static const String routerName = '/course';

  @override
  CoursePageState createState() => CoursePageState();
}

class CoursePageState extends StudyPageState<CoursePage> {
  CourseState state = CourseState.loading;

  CourseData courseData = CourseData.empty();

  /// API-fetched course data (before merging custom courses).
  CourseData? _apiCourseData;

  CustomCourseData _customCourseData = CustomCourseData();

  CourseNotifyData? notifyData;

  bool _semestersReady = false;
  bool _refreshFailed = false;

  String defaultSemesterCode = '';

  String get courseNotifyCacheKey =>
      semesterData?.currentSemester.code ?? ApConstants.semesterLatest;

  @override
  void initState() {
    super.initState();
    AnalyticsUtil.instance.setCurrentScreen('CoursePage', 'course_page.dart');
  }

  @override
  void loadPreview() {
    _semestersReady = false;
    _refreshFailed = false;
    semesterData = AccountCourseCache.loadSemesters();
    if (semesterData == null) {
      // Home may have cached the current timetable without the semester list.
      final String code = AccountCourseCache.currentSemester;
      if (RegExp(r'^\d{4}$').hasMatch(code)) {
        final Semester current = Semester(
          year: code.substring(0, 3),
          value: code.substring(3),
          text: parser(code),
        );
        semesterData = SemesterData(
          data: <Semester>[current],
          defaultSemester: current,
        );
      }
    }
    if (semesterData != null) setSemesters(semesterData!, preview: true);
  }

  @override
  void readSemester() {
    if (_semestersReady) _refreshFailed = false;
    notifyData = null;
    _displayCourses(
      semesterData == null
          ? null
          : AccountCourseCache.loadCourse(courseNotifyCacheKey),
    );
  }

  void _displayCourses(CourseData? official) {
    _apiCourseData = official;
    if (official == null) {
      courseData = CourseData.empty();
      _customCourseData = CustomCourseData();
      state = _refreshFailed ? CourseState.error : CourseState.loading;
      return;
    }
    _customCourseData = AccountCourseCache.loadCustom(courseNotifyCacheKey);
    courseData = official.mergeCustom(_customCourseData.courses);
    state = courseData.courses.isEmpty ? CourseState.empty : CourseState.finish;
  }

  @override
  Widget buildStudy(BuildContext context) {
    final bool editable = school != null && _semestersReady;
    final CustomCourseData visibleCustom = _customCourseData;
    final int visibleAttempt = attempt;
    return CourseScaffold(
      key: ValueKey<String>('$attempt:$courseNotifyCacheKey'),
      state: offline && state == CourseState.loading
          ? CourseState.offlineEmpty
          : state,
      courseData: courseData,
      notifyData: notifyData,
      semesterData: semesterData,
      semesterPickerUiConfig: semesterPickerUiConfig,
      semesterPickerController: picker,
      onSelect: selectSemester,
      // CourseScaffold always invokes this callback, even during preview.
      onRefresh: refresh,
      customHint: offline || _refreshFailed ? ap.offlineCourse : null,
      enableNotifyControl:
          editable &&
          semesterData != null &&
          semesterData?.currentSemester.code == defaultSemesterCode,
      courseNotifySaveKey: courseNotifyCacheKey,
      enableCaptureCourseTable: true,
      enableAddToCalendar: editable,
      enableCustomCourse: editable,
      customCourseData: _customCourseData,
      onCustomCourseChanged: (CustomCourseData data) {
        if (mounted &&
            editable &&
            school != null &&
            identical(visibleCustom, _customCourseData) &&
            session.isCurrentAttempt(visibleAttempt) &&
            data.tag == courseNotifyCacheKey) {
          _onCustomCourseChanged(data, visibleAttempt);
        }
      },
      actions: const <Widget>[],
    );
  }

  void _onCustomCourseChanged(CustomCourseData data, int visibleAttempt) {
    if (_apiCourseData == null) return;
    _customCourseData = data;
    _customCourseData.save(courseNotifyCacheKey);
    setState(() {
      courseData = _apiCourseData!.mergeCustom(data.courses);
    });
    AccountCourseCache.save(
      semester: courseNotifyCacheKey,
      displayed: courseData,
      isCurrent: () => session.isCurrentAttempt(visibleAttempt),
    );
  }

  @override
  Future<void> fetchSemesters(SelcrsHelper client) async {
    final bool Function() current = beginRequest();
    final int revision = AccountCourseCache.changes.value;
    try {
      final FirebaseRemoteConfig remoteConfig =
          FirebaseRemoteConfigUtils.instance.remoteConfig!;
      await remoteConfig.fetch();
      await remoteConfig.activate();
      if (!mounted || !current()) return;
      defaultSemesterCode = remoteConfig.getString(
        Constants.defaultCourseSemesterCode,
      );
      final String rawTimeCodeConfig = remoteConfig.getString(
        Constants.timeCodeConfig,
      );
      TimeCodeConfig.fromRawJson(rawTimeCodeConfig);
      PreferenceUtil.instance.setString(
        Constants.defaultCourseSemesterCode,
        defaultSemesterCode,
      );
      PreferenceUtil.instance.setString(
        Constants.timeCodeConfig,
        rawTimeCodeConfig,
      );
    } catch (exception) {
      if (!mounted || !current()) return;
      defaultSemesterCode = PreferenceUtil.instance.getString(
        Constants.defaultCourseSemesterCode,
        Utils.currentSemesterCode,
      );
    }
    // Never build a Semester from an empty or malformed code: a missing Remote
    // Config parameter does not throw, so it would skip the catch fallback.
    defaultSemesterCode = Utils.semesterCodeOrCurrent(defaultSemesterCode);
    final Semester defaultSemester = Semester(
      year: defaultSemesterCode.substring(0, 3),
      value: defaultSemesterCode.substring(3),
      text: parser(defaultSemesterCode),
    );
    final ApiResult<SemesterData> result = await client.getCourseSemesterData(
      defaultSemester: defaultSemester,
    );
    if (!mounted || !current()) return;
    switch (result) {
      case ApiSuccess<SemesterData>(:final SemesterData data):
        final String semester = PreferenceUtil.instance.getString(
          ApConstants.currentSemesterCode,
          ApConstants.semesterLatest,
        );
        if (semester != defaultSemesterCode) {
          PreferenceUtil.instance.setString(
            ApConstants.currentSemesterCode,
            defaultSemesterCode,
          );
        }
        final List<Semester> parsedData = data.data
            .map(
              (Semester option) => option.copyWith(text: parser(option.text)),
            )
            .toList();
        final SemesterData options = data.copyWith(data: parsedData);
        _semestersReady = true;
        setSemesters(options);
        AccountCourseCache.saveSemesters(options);
        // Home may have finished while Remote Config and the terms loaded.
        if (_apiCourseData != null &&
            AccountCourseCache.refreshedSince(revision, courseNotifyCacheKey)) {
          notifyData = CourseNotifyData.load(courseNotifyCacheKey);
          return;
        }
        await refresh();
      case ApiFailure<SemesterData>():
      case ApiError<SemesterData>():
        _showRefreshFailure();
    }
  }

  void _showRefreshFailure() {
    if (!mounted) return;
    setState(() {
      _refreshFailed = true;
      if (_apiCourseData == null) state = CourseState.error;
    });
  }

  String parser(String text) {
    if (text.length == 4) {
      final String lastCode = text.substring(3);
      String last = '';
      switch (lastCode) {
        case '0':
          last = app.continuingSummerEducationProgram;
        case '1':
          last = app.fallSemester;
        case '2':
          last = app.springSemester;
        case '3':
          last = app.summerSemester;
      }
      String first;
      if (LocaleSettings.currentLocale == AppLocale.en) {
        int year = int.parse(text.substring(0, 3));
        year += 1911;
        first = '$year~${year + 1}';
      } else {
        first = '${text.substring(0, 3)}${app.courseYear}';
      }
      return '$first $last';
    } else {
      return text;
    }
  }

  @override
  Future<void> refresh() async {
    final SelcrsHelper? client = activeSchool;
    if (client == null) return;
    if (!_semestersReady || semesterData == null) {
      if (_refreshFailed) await fetchSemesters(client);
      return;
    }
    final Semester semester = semesterData!.currentSemester;
    notifyData = CourseNotifyData.load(semester.code);
    final bool Function() canSave = beginRequest();
    final CourseData? data = await AccountCourseCache.refresh(
      session,
      semester.code,
      isCurrent: canSave,
    );
    if (!mounted || !canSave()) return;
    if (data == null) {
      _showRefreshFailure();
      return;
    }
    setState(() {
      _refreshFailed = false;
      _displayCourses(data);
      markSemester(semester, courseData.courses.isEmpty);
    });
  }
}
