import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/app.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/pages/study/course_page.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

class _Preferences extends Fake implements PreferenceUtil {
  final Map<String, String> values = <String, String>{};

  @override
  String getString(String key, String fallback) => values[key] ?? fallback;
  @override
  Future<void> setString(String key, String value) async => values[key] = value;
}

class _School extends Fake implements SelcrsHelper {
  final List<Completer<ApiResult<CourseData>>> requests =
      <Completer<ApiResult<CourseData>>>[];

  @override
  Future<ApiResult<SemesterData>> getCourseSemesterData({
    required Semester defaultSemester,
  }) async => ApiSuccess<SemesterData>(
    SemesterData(
      defaultSemester: defaultSemester,
      data: <Semester>[
        defaultSemester,
        const Semester(year: '114', value: '2', text: '1142'),
      ],
    ),
  );

  @override
  Future<ApiResult<CourseData>> getCourseData({
    required String username,
    required TimeCodeConfig timeCodeConfig,
    required String semester,
  }) {
    final Completer<ApiResult<CourseData>> result =
        Completer<ApiResult<CourseData>>();
    requests.add(result);
    return result.future;
  }
}

class _Session extends Fake implements SchoolLoginSession {
  _Session(this.authenticatedClient);
  @override
  String account = 'A';
  @override
  SelcrsHelper? authenticatedClient;
}

class _AppState extends Fake implements MyAppState {
  _AppState(this.loginSession);
  @override
  final SchoolLoginSession loginSession;
  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) =>
      'TestApp';
}

// Exercise the route's actual lifecycle, selection and refresh callbacks
// without rendering the third-party timetable or scheduling any reminders.
class _Page extends CoursePage {
  @override
  CoursePageState createState() => _PageState();
}

class _PageState extends CoursePageState {
  late CourseScaffold timetable;
  @override
  Widget build(BuildContext context) {
    timetable = super.build(context) as CourseScaffold;
    return const SizedBox();
  }
}

CourseData _course(String code) => CourseData(
  courses: <Course>[
    Course(
      code: code,
      title: code,
      times: const <SectionTime>[],
      instructors: const <String>[],
    ),
  ],
  timeCodes: const <TimeCode>[],
);

void main() {
  const MethodChannel channel = MethodChannel('ap_common_plugin');
  final _Preferences prefs = _Preferences();
  late _School school;
  late _Session session;
  late _AppState app;

  setUpAll(() {
    registerApCommonService();
    registerApCommonCore(preference: prefs);
  });
  setUp(() {
    prefs.values
      ..clear()
      ..addAll(<String, String>{
        Constants.defaultCourseSemesterCode: '1151',
        ApConstants.currentSemesterCode: '1151',
      });
    school = _School();
    session = _Session(school);
    app = _AppState(session);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> showPage(WidgetTester tester) async {
    await tester.pumpWidget(ShareDataWidget(data: app, child: _Page()));
    await tester.pump();
  }

  testWidgets(
    'a valid fetch persists and informs home after its route closes',
    (WidgetTester tester) async {
      await showPage(tester);
      expect(school.requests, hasLength(1));
      await tester.pumpWidget(const SizedBox());
      CourseData? observed;
      void readCurrent() => observed = AccountCourseCache.loadCurrent('A');
      AccountCourseCache.changes.addListener(readCurrent);
      addTearDown(() => AccountCourseCache.changes.removeListener(readCurrent));
      final CourseData updated = _course('Updated');
      school.requests.single.complete(ApiSuccess<CourseData>(updated));
      await tester.pump();
      expect(observed, updated);
      expect(AccountCourseCache.loadCurrent('A'), updated);
    },
  );

  testWidgets('a newer route wins when the closed route responds last', (
    WidgetTester tester,
  ) async {
    await showPage(tester);
    await tester.pumpWidget(const SizedBox());
    await showPage(tester);
    expect(school.requests, hasLength(2));
    final CourseData fresh = _course('Fresh');
    school.requests.last.complete(ApiSuccess<CourseData>(fresh));
    await tester.pump();
    school.requests.first.complete(ApiSuccess<CourseData>(_course('Stale')));
    await tester.pump();
    expect(AccountCourseCache.loadCurrent('A'), fresh);
  });

  testWidgets('mounted routes both use the newest accepted timetable', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ShareDataWidget(
        data: app,
        child: Column(children: <Widget>[_Page(), _Page()]),
      ),
    );
    await tester.pump();
    final List<_PageState> pages = tester
        .stateList<_PageState>(find.byType(_Page))
        .toList();
    final ValueChanged<CustomCourseData>? oldEdit =
        pages.first.timetable.onCustomCourseChanged;
    expect(school.requests, hasLength(2));
    final CourseData fresh = _course('Fresh');
    school.requests.last.complete(ApiSuccess<CourseData>(fresh));
    await tester.pump();
    school.requests.first.complete(ApiSuccess<CourseData>(_course('Stale')));
    await tester.pump();
    for (final _PageState page in pages) {
      expect(page.courseData, fresh);
    }
    final String tag = AccountCourseCache.tag('A', '1151');
    oldEdit!(CustomCourseData(tag: tag, courses: _course('Old edit').courses));
    expect(CustomCourseData.load(tag).courses, isEmpty);
    expect(AccountCourseCache.loadCurrent('A'), fresh);
  });

  testWidgets('switching semester or account invalidates pending responses', (
    WidgetTester tester,
  ) async {
    await showPage(tester);
    tester.state<_PageState>(find.byType(_Page)).timetable.onSelect!(1);
    await tester.pump();
    expect(school.requests, hasLength(2));
    school.requests.first.complete(
      ApiSuccess<CourseData>(_course('Old semester')),
    );
    await tester.pump();
    expect(AccountCourseCache.loadCurrent('A'), isNull);

    await tester.pumpWidget(const SizedBox());
    session.account = 'B';
    session.authenticatedClient = _School();
    school.requests.last.complete(
      ApiSuccess<CourseData>(_course('Wrong account')),
    );
    await tester.pump();
    expect(CourseData.load(AccountCourseCache.tag('A', '1142')), isNull);
    expect(CourseData.load(AccountCourseCache.tag('B', '1142')), isNull);
  });
}
