import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/app.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/l10n/strings.g.dart' as local;
import 'package:nsysu_ap/pages/setting_page.dart';
import 'package:nsysu_ap/pages/study/course_page.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';
import 'package:nsysu_ap/utils/course_reminders.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';
import 'package:package_info_plus/package_info_plus.dart';

class _Preferences extends Fake implements PreferenceUtil {
  final Map<String, Object> values = <String, Object>{};
  bool dropCounter = false;
  bool dropReminder = false;
  Completer<void>? pauseOwnedWrites;
  @override
  List<String> getStringList(String key, List<String> fallback) =>
      values[key] as List<String>? ?? fallback;
  @override
  int getInt(String key, int fallback) => values[key] as int? ?? fallback;
  @override
  Future<void> setInt(String key, int value) async {
    if (!dropCounter) values[key] = value;
  }

  @override
  Set<String> getKeys() => values.keys.toSet();
  @override
  String getString(String key, String fallback) =>
      values[key] as String? ?? fallback;
  @override
  Future<void> setString(String key, String value) async {
    if (key.contains('.course_notify_data_account-v1.')) {
      if (dropReminder) return;
      await pauseOwnedWrites?.future;
    }
    values[key] = value;
  }

  @override
  bool getBool(String key, bool fallback) => values[key] as bool? ?? fallback;
  @override
  Future<void> setBool(String key, bool value) async => values[key] = value;
  @override
  Future<bool> remove(String key) async {
    values.remove(key);
    return true;
  }
}

class _Device extends Fake implements NotificationUtil, UiUtil {
  final Map<int, CourseNotify> alarms = <int, CourseNotify>{};
  final List<String> messages = <String>[];
  bool failToSchedule = false;
  @override
  bool get isSupport => true;
  @override
  Future<void> scheduleCourseNotify({
    required BuildContext context,
    required CourseNotify courseNotify,
    required int weekday,
    bool enableVibration = true,
    int beforeMinutes = 10,
    String? androidResourceIcon,
    VoidCallback? onSelectNotification,
  }) async {
    if (failToSchedule) throw StateError('fixture');
    alarms[courseNotify.id] = courseNotify;
  }

  @override
  Future<void> cancelNotify({required int id}) async => alarms.remove(id);
  @override
  Future<void> cancelAll() async => alarms.clear();
  @override
  void showToast(BuildContext context, String message, {int? gravity}) =>
      messages.add(message);
}

class _School extends Fake implements SelcrsHelper {
  @override
  Future<ApiResult<GeneralResponse>> login({
    required String username,
    required String password,
    int errorCount = 0,
  }) async => ApiSuccess<GeneralResponse>(GeneralResponse.success());
  @override
  Future<ApiResult<SemesterData>> getCourseSemesterData({
    required Semester defaultSemester,
  }) async => ApiSuccess<SemesterData>(
    SemesterData(
      defaultSemester: defaultSemester,
      data: <Semester>[defaultSemester],
    ),
  );
  @override
  Future<ApiResult<CourseData>> getCourseData({
    required String username,
    required TimeCodeConfig timeCodeConfig,
    required String semester,
  }) async => ApiSuccess<CourseData>(
    CourseData(
      courses: <Course>[
        Course(
          code: username,
          title: 'Course $username',
          instructors: const <String>[],
          times: const <SectionTime>[
            SectionTime(weekday: 1, index: 0),
            SectionTime(weekday: 2, index: 1),
          ],
        ),
      ],
      timeCodes: const <TimeCode>[
        TimeCode(title: '1', startTime: '09:00', endTime: '10:00'),
        TimeCode(title: '2', startTime: '10:00', endTime: '11:00'),
      ],
    ),
  );
}

class _App extends Fake implements MyAppState {
  _App(this.loginSession);
  @override
  final SchoolLoginSession loginSession;
  @override
  String get languagePreference => '';
  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) =>
      'TestApp';
}

void main() {
  final _Preferences prefs = _Preferences();
  final _Device device = _Device();
  late SchoolLoginSession session;
  final GlobalKey<NavigatorState> navigator = GlobalKey<NavigatorState>();

  setUpAll(() {
    registerApCommonCore(preference: prefs);
    registerApCommonService();
    registerApCommonFlutter(
      ui: device,
      platform: ApPlatformUtil(),
      media: ApMediaUtil(),
      platformCalendar: ApPlatformCalendarUtil(),
      notification: device,
      appStore: ApAppStoreUtil(),
    );
    PackageInfo.setMockInitialValues(
      appName: 'Test',
      packageName: 'test',
      version: '1',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  Future<void> switchAccount(WidgetTester tester, String account) async {
    await session.logout();
    await session.login(
      username: account,
      password: 'fixture',
      rememberPassword: false,
      autoLogin: false,
    );
    await tester.pumpAndSettle();
  }

  Future<void> showApp(WidgetTester tester) async {
    prefs.values
      ..clear()
      ..addAll(<String, Object>{
        Constants.defaultCourseSemesterCode: '1151',
        ApConstants.currentSemesterCode: '1151',
      });
    prefs.dropCounter = false;
    prefs.dropReminder = false;
    prefs.pauseOwnedWrites = null;
    device.alarms.clear();
    device.messages.clear();
    device.failToSchedule = false;
    session = SchoolLoginSession(
      prefs,
      adoptLegacyCourses: (_) async {},
      newClient: _School.new,
    );
    addTearDown(session.dispose);
    const MethodChannel widget = MethodChannel('ap_common_plugin');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      widget,
      (_) async => null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        widget,
        null,
      ),
    );
    final _App app = _App(session);
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: session,
        builder: (_, _) => ShareDataWidget(
          data: app,
          child: TranslationProvider(
            child: local.TranslationProvider(
              child: ApTheme(
                themeMode: ThemeMode.light,
                preferences: prefs,
                child: MaterialApp(
                  navigatorKey: navigator,
                  home: CoursePage(),
                  routes: <String, WidgetBuilder>{
                    '/settings': (_) => SettingPage(),
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await switchAccount(tester, 'A');
  }

  Future<void> selectSlot(
    WidgetTester tester,
    String title,
    String time, {
    bool settings = false,
    required bool checked,
  }) async {
    await tester.tap(
      settings ? find.text(ap.courseNotify) : find.byTooltip(ap.courseNotify),
    );
    await tester.pumpAndSettle();
    final Finder slot = find.ancestor(
      of: find.textContaining(time),
      matching: find.byType(CheckboxListTile),
    );
    final CheckboxListTile checkbox = tester.widget<CheckboxListTile>(slot);
    expect((checkbox.title! as Text).data, title);
    expect(checkbox.value, checked);
    await tester.tap(slot);
    await tester.pumpAndSettle();
  }

  testWidgets('A and B schedule and cancel their own weekly course slots', (
    WidgetTester tester,
  ) async {
    await showApp(tester);
    await selectSlot(tester, 'Course A', '09:00', checked: false);
    final int firstA = device.alarms.keys.single;
    await switchAccount(tester, 'B');
    await selectSlot(tester, 'Course B', '09:00', checked: false);
    final int b = device.alarms.entries
        .singleWhere((MapEntry<int, CourseNotify> e) => e.value.code == 'B')
        .key;
    expect(b, isNot(firstA));
    await switchAccount(tester, 'A');
    await selectSlot(tester, 'Course A', '10:00', checked: false);
    expect(device.alarms, hasLength(3));
    await selectSlot(tester, 'Course A', '09:00', checked: true);
    expect(device.alarms[firstA], isNull);
    expect(device.alarms[b]?.code, 'B');
    await switchAccount(tester, 'B');
    navigator.currentState!.pushNamed('/settings');
    await tester.pumpAndSettle();
    await selectSlot(
      tester,
      'Course B',
      '09:00',
      settings: true,
      checked: true,
    );
    expect(device.alarms.values.single.code, 'A');
    expect(device.alarms.values.single.startTime, '10:00');
    expect(
      CourseNotifyData.load(AccountCourseCache.tag('B', '1151')).data,
      isEmpty,
    );
  });

  testWidgets(
    'failure, retry and ambiguous historical IDs keep other alarms intact',
    (WidgetTester tester) async {
      await showApp(tester);
      final String tag = AccountCourseCache.tag('A', '1151');
      final BuildContext context = tester.element(find.byType(CoursePage));
      const CourseNotify slot = CourseNotify(
        id: 2,
        code: 'history',
        weekday: 1,
        startTime: '09:00',
      );
      const CourseNotifyData old = CourseNotifyData(
        data: <CourseNotify>[slot],
        lastId: 2,
      );
      old.save(tag);
      old.save('1142');
      device.alarms[2] = slot;
      await expectLater(
        CourseReminders.setEnabled(
          context: context,
          tag: tag,
          slot: slot,
          enabled: false,
          isCurrent: () => true,
        ),
        throwsStateError,
      );
      expect(device.alarms[2], slot);
      expect(CourseNotifyData.load(tag).data, <CourseNotify>[slot]);
      device.failToSchedule = true;
      await selectSlot(tester, 'Course A', '10:00', checked: false);
      expect(device.messages.last, ap.somethingError);
      expect(CourseNotifyData.load(tag).data, <CourseNotify>[slot]);
      device.failToSchedule = false;
      await selectSlot(tester, 'Course A', '10:00', checked: false);
      expect(device.alarms, hasLength(2));
      expect(device.alarms[2], slot);
      await CourseReminders.clearAll(device);
      expect(device.alarms, isEmpty);
      expect(CourseNotifyData.load('1142').data, isEmpty);
    },
  );
  testWidgets('alarm ownership and ID must persist before native scheduling', (
    WidgetTester tester,
  ) async {
    await showApp(tester);
    final String tag = AccountCourseCache.tag('A', '1151');
    prefs.dropCounter = true;
    await selectSlot(tester, 'Course A', '10:00', checked: false);
    expect(device.messages.last, ap.somethingError);
    expect(device.alarms, isEmpty);
    prefs.dropCounter = false;
    prefs.dropReminder = true;
    await selectSlot(tester, 'Course A', '10:00', checked: false);
    expect(device.messages.last, ap.somethingError);
    expect(device.alarms, isEmpty);
    prefs.dropReminder = false;
    await selectSlot(tester, 'Course A', '10:00', checked: false);
    expect(device.alarms.keys.single, isNegative);
    prefs.dropReminder = true;
    await selectSlot(tester, 'Course A', '10:00', checked: true);
    expect(device.messages.last, ap.somethingError);
    expect(device.alarms, isEmpty);
    expect(CourseNotifyData.load(tag).data, hasLength(1));
    prefs.dropReminder = false;
    await selectSlot(tester, 'Course A', '10:00', checked: true);
    expect(CourseNotifyData.load(tag).data, isEmpty);
  });

  testWidgets(
    'clear all waits for legacy adoption to finish copying reminders',
    (WidgetTester tester) async {
      await showApp(tester);
      const CourseNotify old = CourseNotify(
        id: 6,
        code: 'legacy',
        startTime: '09:00',
        weekday: 1,
      );
      const CourseNotifyData(data: <CourseNotify>[old], lastId: 6).save('1151');
      device.alarms[6] = old;
      final Completer<void> gate = Completer<void>();
      prefs.pauseOwnedWrites = gate;
      final Future<void> adoption = AccountCourseCache.adoptLegacy('A');
      final Future<void> clearing = CourseReminders.clearAll(device);
      await tester.pump();
      expect(device.alarms, contains(6));
      gate.complete();
      await Future.wait(<Future<void>>[adoption, clearing]);
      expect(device.alarms, isEmpty);
      expect(
        CourseNotifyData.load(AccountCourseCache.tag('A', '1151')).data,
        isEmpty,
      );
    },
  );
}
