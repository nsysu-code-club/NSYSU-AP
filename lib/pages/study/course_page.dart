import 'package:ap_common/ap_common.dart'
    hide AppLocale, AppLocaleUtils, LocaleSettings, TranslationProvider;
import 'package:ap_common_firebase/ap_common_firebase.dart';
import 'package:flutter/material.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/pages/study/semester_picker_config.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';
import 'package:nsysu_ap/utils/app_localizations.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/utils/utils.dart';
import 'package:nsysu_ap/widgets/course_reminder_picker.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

class CoursePage extends StatefulWidget {
  static const String routerName = '/course';

  @override
  CoursePageState createState() => CoursePageState();
}

class CoursePageState extends State<CoursePage> {
  CourseState state = CourseState.loading;

  late TimeCodeConfig timeCodeConfig;

  SemesterData? semesterData;
  CourseData courseData = CourseData.empty();

  /// API-fetched course data (before merging custom courses).
  CourseData? _apiCourseData;

  CustomCourseData _customCourseData = CustomCourseData();

  String? customStateHint;
  String? customHint;

  bool isOffline = false;

  String defaultSemesterCode = '';

  SemesterPickerController _pickerController = SemesterPickerController();

  late SchoolLoginSession _session;
  SelcrsHelper? _client;
  int _request = 0;
  bool Function()? _latestRefresh;

  String get courseNotifyCacheKey => AccountCourseCache.tag(
    _session.account,
    semesterData?.currentSemester.code ?? ApConstants.semesterLatest,
  );

  bool _current(SelcrsHelper client, int request) =>
      mounted && _session.authenticatedClient == client && _request == request;

  @override
  void initState() {
    super.initState();
    AccountCourseCache.changes.addListener(_useNewerCourseData);
    AnalyticsUtil.instance.setCurrentScreen('CoursePage', 'course_page.dart');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _session = ShareDataWidget.of(context)!.data.loginSession;
    final SelcrsHelper? client = _session.authenticatedClient;
    if (client == _client) return;
    if (_client != null) {
      _pickerController.dispose();
      _pickerController = SemesterPickerController();
    }
    _client = client;
    _request++;
    _latestRefresh = null;
    semesterData = null;
    _apiCourseData = null;
    courseData = CourseData.empty();
    _customCourseData = CustomCourseData();
    customHint = null;
    state = CourseState.loading;
    if (client != null) _getSemester(client);
  }

  @override
  void dispose() {
    AccountCourseCache.changes.removeListener(_useNewerCourseData);
    _pickerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_client == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(ap.notLogin)),
      );
    }
    final CustomCourseData visibleCustom = _customCourseData;
    final String tag = courseNotifyCacheKey;
    final SelcrsHelper? client = _client;
    return CourseScaffold(
      key: ValueKey<String>(courseNotifyCacheKey),
      state: state,
      courseData: courseData,
      semesterData: semesterData,
      semesterPickerUiConfig: semesterPickerUiConfig,
      semesterPickerController: _pickerController,
      onSelect: (int index) {
        setState(() {
          semesterData = semesterData!.copyWith(currentIndex: index);
          _apiCourseData = null;
          _customCourseData = CustomCourseData();
          courseData = CourseData.empty();
          state = CourseState.loading;
        });
        _getCourseTables();
      },
      onRefresh: () async {
        await _getCourseTables();
      },
      customHint: isOffline ? ap.offlineCourse : null,
      enableNotifyControl: false,
      courseNotifySaveKey: courseNotifyCacheKey,
      enableCaptureCourseTable: true,
      enableCustomCourse: true,
      customCourseData: _customCourseData,
      onCustomCourseChanged: (CustomCourseData data) {
        if (identical(visibleCustom, _customCourseData)) {
          _onCustomCourseChanged(data);
        }
      },
      actions: <Widget>[
        if (semesterData != null &&
            semesterData!.currentSemester.code == defaultSemesterCode)
          IconButton(
            tooltip: ap.courseNotify,
            icon: const Icon(Icons.alarm),
            onPressed: () => showCourseReminderPicker(
              context,
              session: _session,
              tag: tag,
              timetable: courseData,
              isCurrent: () =>
                  mounted &&
                  _session.authenticatedClient == client &&
                  courseNotifyCacheKey == tag,
            ),
          ),
      ],
    );
  }

  void _onCustomCourseChanged(CustomCourseData data) {
    final SelcrsHelper? client = _client;
    final CourseData? official = _apiCourseData;
    final int request = _request;
    if (client == null ||
        !_current(client, request) ||
        _latestRefresh?.call() != true ||
        official == null ||
        data.tag != courseNotifyCacheKey) {
      return;
    }
    _customCourseData = data;
    _customCourseData.save(courseNotifyCacheKey);
    setState(() {
      courseData = official.mergeCustom(data.courses);
    });
    if (semesterData!.currentSemester.code ==
        AccountCourseCache.currentSemester) {
      AccountCourseCache.showCurrentWidget(
        courseData,
        isCurrent: () =>
            _session.authenticatedClient == client &&
            _request == request &&
            _latestRefresh?.call() == true,
      );
    }
  }

  Future<void> _getSemester(SelcrsHelper client) async {
    final int request = ++_request;
    FirebaseRemoteConfig remoteConfig;
    try {
      remoteConfig = FirebaseRemoteConfigUtils.instance.remoteConfig!;
      await remoteConfig.fetch();
      await remoteConfig.activate();
      if (!_current(client, request)) return;
      defaultSemesterCode = remoteConfig.getString(
        Constants.defaultCourseSemesterCode,
      );
      final String rawTimeCodeConfig = remoteConfig.getString(
        Constants.timeCodeConfig,
      );
      timeCodeConfig = TimeCodeConfig.fromRawJson(rawTimeCodeConfig);
      PreferenceUtil.instance.setString(
        Constants.defaultCourseSemesterCode,
        defaultSemesterCode,
      );
      PreferenceUtil.instance.setString(
        Constants.timeCodeConfig,
        rawTimeCodeConfig,
      );
    } catch (exception) {
      if (!_current(client, request)) return;
      defaultSemesterCode = PreferenceUtil.instance.getString(
        Constants.defaultCourseSemesterCode,
        Utils.currentSemesterCode,
      );
      timeCodeConfig = TimeCodeConfig.fromRawJson(
        PreferenceUtil.instance.getString(
          Constants.timeCodeConfig,
          //ignore: lines_longer_than_80_chars
          '{  "timeCodes":[{"title":"A",         "startTime": "7:00"         ,"endTime": "7:50"        },{       "title":"1",         "startTime": "8:10"         ,"endTime": "9:00"        },{       "title":"2",         "startTime": "9:10"         ,"endTime": "10:00"        },{       "title":"3",         "startTime": "10:10"         ,"endTime": "11:00"        },{       "title":"4",         "startTime": "11:10"         ,"endTime": "12:00"        },{       "title":"B",         "startTime": "12:10"         ,"endTime": "13:00"        },{       "title":"5",         "startTime": "13:10"         ,"endTime": "14:00"        },{       "title":"6",         "startTime": "14:10"         ,"endTime": "15:00"        },{       "title":"7",         "startTime": "15:10"         ,"endTime": "16:00"        },{       "title":"8",         "startTime": "16:10"         ,"endTime": "17:00"        },{       "title":"9",         "startTime": "17:10"         ,"endTime": "18:00"        },{       "title":"C",         "startTime": "18:20"         ,"endTime": "19:10"        },{       "title":"D",         "startTime": "19:15"         ,"endTime": "20:05"        },{       "title":"E",         "startTime": "20:10"         ,"endTime": "21:00"        },{       "title":"F",         "startTime": "21:05"         ,"endTime": "21:55"        }] }',
        ),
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
    if (!_current(client, request)) return;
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
        semesterData = data.copyWith(data: parsedData);
        semesterData = semesterData!.copyWith(
          currentIndex: semesterData!.defaultIndex,
        );
        _getCourseTables();
      case ApiFailure<SemesterData>():
        setState(() {
          customHint = ap.offlineCourse;
          state = CourseState.finish;
        });
      case ApiError<SemesterData>():
        setState(() => state = CourseState.error);
    }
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

  Future<void> _getCourseTables() async {
    final SelcrsHelper? client = _client;
    if (client == null || client != _session.authenticatedClient) return;
    if (semesterData == null) {
      await _getSemester(client);
      return;
    }
    final int request = ++_request;
    final String account = _session.account;
    final Semester semester = semesterData!.currentSemester;
    final String tag = courseNotifyCacheKey;
    final bool Function() latest = AccountCourseCache.beginRefresh(
      account,
      semester.code,
    );
    _latestRefresh = latest;
    bool canSave() =>
        _session.authenticatedClient == client &&
        _request == request &&
        latest();
    final ApiResult<CourseData> result = await client.getCourseData(
      username: account,
      timeCodeConfig: timeCodeConfig,
      semester: semester.code,
    );
    if (!canSave()) return;
    switch (result) {
      case ApiSuccess<CourseData>(:final CourseData data):
        final CustomCourseData custom = CustomCourseData.load(tag);
        final CourseData displayed = data.mergeCustom(custom.courses);
        if (mounted) _displayCourseData(data, custom, displayed, semester);
        await AccountCourseCache.save(
          account: account,
          semester: semester.code,
          official: data,
          displayed: displayed,
          isCurrent: canSave,
        );
      case ApiFailure<CourseData>():
        if (!mounted) return;
        _pickerController.markSemesterHasData(semester);
        setState(() {
          customHint = ap.offlineCourse;
          state = CourseState.finish;
        });
      case ApiError<CourseData>():
        if (!mounted) return;
        _pickerController.markSemesterHasData(semester);
        setState(() => state = CourseState.error);
    }
  }

  void _useNewerCourseData() {
    final CourseCacheUpdate? update = AccountCourseCache.changes.value;
    if (update == null ||
        _client == null ||
        _client != _session.authenticatedClient ||
        semesterData == null ||
        _latestRefresh?.call() != false ||
        update.tag != courseNotifyCacheKey) {
      return;
    }
    final CourseData? official = CourseData.load(update.tag);
    if (official == null) return;
    final CustomCourseData custom = CustomCourseData.load(update.tag);
    _latestRefresh = update.isLatest;
    _displayCourseData(
      official,
      custom,
      official.mergeCustom(custom.courses),
      semesterData!.currentSemester,
    );
  }

  void _displayCourseData(
    CourseData official,
    CustomCourseData custom,
    CourseData displayed,
    Semester semester,
  ) {
    setState(() {
      _apiCourseData = official;
      _customCourseData = custom;
      courseData = displayed;
      if (displayed.courses.isEmpty) {
        state = CourseState.empty;
        _pickerController.markSemesterEmpty(semester);
      } else {
        state = CourseState.finish;
        _pickerController.markSemesterHasData(semester);
      }
    });
  }
}
