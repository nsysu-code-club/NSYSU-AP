import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/pages/home_page.dart';
import 'package:nsysu_ap/pages/study/course_page.dart';
import 'package:nsysu_ap/pages/study/score_page.dart';
import 'package:nsysu_ap/pages/study/study_page_state.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';
import 'package:nsysu_ap/utils/app_localizations.dart' as local;
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/automatic_school_login.dart';
import 'package:nsysu_ap/widgets/school_login_progress_banner.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

import 'support/fake_school.dart';

typedef _Cache = AccountCourseCache;
const Semester fall = Semester(year: '115', value: '1', text: '1151');
const SemesterData terms = SemesterData(
  defaultSemester: fall,
  data: <Semester>[
    fall,
    Semester(year: '115', value: '2', text: '1152'),
  ],
);

class _Notifications extends Fake implements NotificationUtil {
  bool cancelled = false;
  @override
  bool get isSupport => true;
  @override
  Future<void> cancelAll() async => cancelled = true;
}

class _School extends FakeSchool {
  Reply<SemesterData>? pendingTerms;
  final List<Reply<CourseData>> courses = <Reply<CourseData>>[];
  final List<Reply<ScoreData>> grades = <Reply<ScoreData>>[];
  @override
  Future<ApiResult<SemesterData>> getCourseSemesterData({
    required Semester defaultSemester,
  }) async => pendingTerms?.future ?? const ApiSuccess<SemesterData>(terms);
  @override
  Future<ApiResult<CourseData>> getCourseData({
    required String username,
    required TimeCodeConfig timeCodeConfig,
    required String semester,
  }) {
    courses.add(Reply<CourseData>());
    return courses.last.future;
  }

  @override
  Future<ApiResult<ScoreSemesterData>> getScoreSemesterData() async =>
      ApiSuccess<ScoreSemesterData>(
        ScoreSemesterData(
          years: <SemesterOptions>[SemesterOptions(value: '115', text: '115')],
          semesters: <SemesterOptions>[
            for (final Semester t in terms.data)
              SemesterOptions(value: t.value, text: t.text),
          ],
        ),
      );
  @override
  Future<ApiResult<ScoreData>> getScoreData({
    required String? year,
    required String? semester,
    bool searchPreScore = false,
  }) {
    grades.add(Reply<ScoreData>());
    return grades.last.future;
  }
}

// Exercise both routes without rendering third-party charts or reminders.
class _Courses extends CoursePage {
  @override
  CoursePageState createState() => _CourseState();
}

mixin _Capture<T extends StatefulWidget> on StudyPageState<T> {
  late Widget view;
  @override
  Widget build(BuildContext context) {
    view = super.build(context);
    return const SizedBox();
  }
}

class _Grades extends ScorePage {
  @override
  ScorePageState createState() => _ScoreState();
}

class _CourseState extends CoursePageState with _Capture<CoursePage> {}

class _ScoreState extends ScorePageState with _Capture<ScorePage> {}

class _Home extends HomePage {
  @override
  HomePageState createState() => _HomeState();
}

class _HomeState extends HomePageState {
  @override
  void initPlatformServices() {}
}

void main() {
  final FakeLoginPreferences prefs = FakeLoginPreferences();
  final CourseData cached = CourseData.fromRawJson(
    '{"courses":[{"code":"A","title":"Cached","sectionTimes":['
    '{"weekday":${DateTime.now().weekday},"index":0}],"instructors":[]}],'
    '"timeCodes":[{"title":"1","startTime":"08:10","endTime":"09:00"}]}',
  );
  final ScoreData saved = ScoreData.empty().copyWith(
    scores: <Score>[
      Score.fromJson(<String, dynamic>{'title': 'Saved', 'units': '3'}),
    ],
  );
  final CourseData fresh = CourseData.empty();
  late SchoolLoginSession session;
  late _School school;
  late _CourseState course;
  late _ScoreState score;
  CourseScaffold timetable() => course.view as CourseScaffold;
  ScoreScaffold report() => score.view as ScoreScaffold;

  setUpAll(() {
    registerApCommonService();
    registerApCommonCore(preference: prefs);
  });

  Future<void> prepare(
    WidgetTester tester, {
    bool seed = true,
    bool home = false,
  }) async {
    prefs.resetSaved();
    prefs.values
      ..[Constants.defaultCourseSemesterCode] = '1151'
      ..[ApConstants.currentSemesterCode] = '1151';
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('ap_common_plugin'),
      (_) async => null,
    );
    if (seed) {
      cached.save('1151');
      await _Cache.saveSemesters(terms);
      await _Cache.saveScoreSemesters(terms);
      await _Cache.saveScore('115_1', saved);
    }
    school = _School();
    session = SchoolLoginSession(
      prefs,
      newClient: () => school,
      onAuthenticated: home ? _Cache.refreshToday : null,
    );
    addTearDown(session.dispose);
  }

  Future<void> open(
    WidgetTester tester, {
    bool seed = true,
    bool home = false,
  }) async {
    await prepare(tester, seed: seed, home: home);
    unawaited(session.restore());
    final Widget pages = Stack(children: <Widget>[_Courses(), _Grades()]);
    await tester.pumpWidget(
      FakeLoginAppState(session).wrap(MaterialApp(home: pages)),
    );
    course = tester.state(find.byType(_Courses));
    score = tester.state(find.byType(_Grades));
    expect(school.courses, isEmpty);
    expect(school.grades, isEmpty);
  }

  Future<CourseData?> homeRefresh() => _Cache.refreshToday(session);

  Future<void> accept(WidgetTester tester) {
    school.accept();
    return tester.pumpAndSettle();
  }

  testWidgets(
    'failed announcements keep schedule and both routes during login',
    (WidgetTester t) async {
      AnnouncementHelper.reInstance();
      addTearDown(AnnouncementHelper.reInstance);
      int requests = 0;
      AnnouncementHelper.instance.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest:
              (RequestOptions options, RequestInterceptorHandler handler) {
                requests++;
                handler.reject(DioException(requestOptions: options));
              },
        ),
      );
      await prepare(t, home: true);
      final Widget app = MaterialApp(
        home: AutomaticSchoolLogin(child: _Home()),
        builder: (_, Widget? child) => ListenableBuilder(
          listenable: session,
          builder: (_, _) => SchoolLoginProgressBanner(
            progress: session.progress,
            child: child!,
          ),
        ),
      );
      await t.pumpWidget(
        FakeLoginAppState(session).wrap(local.TranslationProvider(child: app)),
      );

      Future<void> animate() async {
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
      }

      await animate();
      expect(find.textContaining(ap.retry), findsOneWidget);
      expect(find.text('Cached'), findsOneWidget);
      for (final (String label, Type page) in <(String, Type)>[
        (ap.course, CoursePage),
        (ap.score, ScorePage),
      ]) {
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        await t.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(label),
          ),
        );
        await animate();
        expect(find.byType(page), findsOneWidget);
        await t.binding.handlePopRoute();
        await animate();
      }
      expect(school.courses, isEmpty);
      expect(school.grades, isEmpty);

      Future<void> retryAnnouncements() async {
        final int before = requests;
        await t.tap(find.textContaining(ap.retry));
        await animate();
        expect(requests, before + 1);
      }

      school.accept();
      await animate();
      expect(session.isAuthenticated, isTrue);
      await retryAnnouncements();
      expect(find.text('Cached'), findsOneWidget);
      await session.logout();
      await animate();
      expect(find.text('Cached'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text(ap.login),
        ),
        findsOneWidget,
      );
      await retryAnnouncements();
    },
  );

  testWidgets('share refresh, revoke on logout', (WidgetTester t) async {
    await open(t, home: true);
    expect(timetable().enableCustomCourse, isFalse);
    expect(course.courseData, cached);
    expect(report().scoreData, saved);
    await accept(t);
    final int before = _Cache.changes.value;
    final Future<CourseData?> home = homeRefresh();
    expect(course.courseData, cached);
    expect(report().scoreData, saved);
    school.courses.single.succeed(fresh);
    school.grades.single.succeed(ScoreData.empty());
    await t.pumpAndSettle();
    expect(await home, fresh);
    expect(_Cache.changes.value, before + 1);
    expect(course.courseData, fresh);
    expect(_Cache.loadCurrent(), fresh);
    expect(report().scoreData, ScoreData.empty());
    await session.logout();
    await t.pump();
    expect(score.view, isNot(isA<ScoreScaffold>()));
    expect(course.view, isNot(isA<CourseScaffold>()));
  });

  for (final bool seed in <bool>[true, false]) {
    testWidgets('offline with saved data: $seed', (WidgetTester t) async {
      await open(t, seed: seed);
      school.failLogin(DioExceptionType.connectionError);
      await t.pumpAndSettle();
      expect(
        report().state,
        seed ? ScoreState.finish : ScoreState.offlineEmpty,
      );
      expect(report().scoreData, seed ? saved : null);
      expect(report().onRefresh, isNull);
      expect(
        timetable().state,
        seed ? CourseState.finish : CourseState.offlineEmpty,
      );
      expect(timetable().enableCustomCourse, isFalse);
      await timetable().onRefresh!();
      if (seed) {
        course.picker.markSemesterLoading(terms.data[1]);
        score.picker.markSemesterLoading(terms.data[1]);
        timetable().onSelect!(1);
        report().onSelect!(1);
        await t.pump();
        expect(course.picker.loadingSemesters, isEmpty);
        expect(score.picker.loadingSemesters, isEmpty);
      }
      expect(school.courses, isEmpty);
      expect(school.grades, isEmpty);
    });
  }

  testWidgets('home wins race, manual refresh works', (WidgetTester t) async {
    await open(t, seed: false, home: true);
    school.pendingTerms = Reply<SemesterData>();
    await accept(t);
    final Future<CourseData?> home = homeRefresh();
    school.courses.single.succeed(cached);
    await t.pump();
    expect(await home, cached);
    school.pendingTerms!.succeed(terms);
    await t.pumpAndSettle();
    expect(school.courses, hasLength(1));
    expect(course.courseData, cached);
    timetable().onRefresh!();
    expect(school.courses, hasLength(2));
    school.courses.last.fail();
    await t.pumpAndSettle();
    expect(course.courseData, cached);
    expect(_Cache.loadCurrent(), cached);
  });

  testWidgets('old login cannot replace new request', (WidgetTester t) async {
    await open(t);
    await accept(t);
    final _School old = school;
    final Future<CourseData?> previous = homeRefresh();
    await session.logout();
    school = _School();
    unawaited(session.loginAs('B2'));
    await accept(t);
    final Future<CourseData?> current = homeRefresh();
    old.courses.single.succeed(cached);
    await t.pump();
    expect(await previous, isNull);
    expect(homeRefresh(), same(current));
    school.courses.single.succeed(fresh);
    await t.pumpAndSettle();
    expect(await current, fresh);
    expect(course.courseData, fresh);
  });

  testWidgets('discard stale replies', (WidgetTester t) async {
    await open(t, seed: false);
    expect(report().state, ScoreState.loading);
    await accept(t);
    timetable().onSelect!(1);
    report().onSelect!(1);
    school.grades.last.succeed(saved);
    await t.pump();
    school.grades.first.succeed(ScoreData.empty());
    school.courses.first.succeed(fresh);
    await t.pumpAndSettle();
    expect(report().scoreData, saved);
    expect(_Cache.loadScore('115_2'), saved);
    expect(_Cache.loadScore('115_1'), isNull);
    expect(_Cache.loadCurrent(), isNull);
    await session.logout();
    school.courses.last.succeed(fresh);
    await t.pump();
    expect(_Cache.loadCourse('1152'), isNull);
  });

  testWidgets('leave page and clear cache', (WidgetTester t) async {
    await open(t);
    await accept(t);
    final NavigatorState nav = Navigator.of(score.context);
    unawaited(
      nav.push(MaterialPageRoute<void>(builder: (_) => const SizedBox())),
    );
    await t.pumpAndSettle();
    school.grades.single.fail();
    await t.pump();
    nav.pop();
    await t.pumpAndSettle();
    expect(report().scoreData, saved);
    expect(_Cache.loadScore('115_1'), saved);
    await t.pumpWidget(const SizedBox());
    school.courses.single.succeed(fresh);
    await t.pump();
    expect(_Cache.loadCurrent(), fresh);

    final _Notifications notifications = _Notifications();
    const String reminder = 'ap_common.course_notify_data_1151';
    const String custom = 'ap_common.custom_course_data_1151';
    prefs.values[reminder] = 'old';
    prefs.values[custom] = 'custom';
    prefs.rejectedKey = reminder;
    final Future<CourseData?> lateReply = homeRefresh();
    await expectLater(_Cache.clear(notifications), throwsStateError);
    school.courses.last.succeed(cached);
    expect(await lateReply, isNull);
    expect(notifications.cancelled, isTrue);
    expect(_Cache.loadCurrent(), isNull);
    expect(_Cache.loadSemesters(), isNull);
    expect(_Cache.loadScoreSemesters(), isNull);
    expect(_Cache.loadScore('115_1'), isNull);
    prefs.rejectedKey = null;
    await _Cache.clear(notifications);
    expect(prefs.values, isNot(contains(reminder)));
    expect(prefs.values[custom], 'custom');
  });
}
