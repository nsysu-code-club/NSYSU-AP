import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';

class _Preferences extends Fake implements PreferenceUtil {
  final Map<String, String> values = <String, String>{};
  final Map<String, List<String>> lists = <String, List<String>>{};
  String? failedRemoval;
  String? ignoredWrite;
  final List<String> writes = <String>[];

  @override
  String getString(String key, String defaultValue) =>
      values[key] ?? defaultValue;

  @override
  Future<void> setString(String key, String data) async {
    writes.add(key);
    if (key != ignoredWrite) values[key] = data;
  }

  @override
  List<String> getStringList(String key, List<String> fallback) =>
      lists[key] ?? fallback;

  @override
  Future<void> setStringList(String key, List<String> data) async =>
      lists[key] = data;

  @override
  Set<String> getKeys() => <String>{...values.keys, ...lists.keys};

  @override
  Future<bool> remove(String key) async =>
      key != failedRemoval &&
      (values.remove(key) != null || lists.remove(key) != null);
}

class _Notifications extends Fake implements NotificationUtil {
  _Notifications({this.fail = false});
  final bool fail;
  int cancellations = 0;

  @override
  Future<void> cancelAll() async {
    cancellations++;
    if (fail) throw StateError('Platform cancellation failed');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel channel = MethodChannel('ap_common_plugin');
  final _Preferences prefs = _Preferences();
  final List<String> widgetCalls = <String>[];
  const CourseData course = CourseData(
    courses: <Course>[
      Course(
        code: 'A',
        title: 'A only',
        times: <SectionTime>[],
        instructors: <String>[],
      ),
    ],
    timeCodes: <TimeCode>[],
  );

  Future<void> save(
    String account,
    String semester, {
    bool Function()? isCurrent,
  }) => AccountCourseCache.save(
    account: account,
    semester: semester,
    official: course,
    displayed: course,
    isCurrent: isCurrent ?? () => true,
  );

  setUpAll(() => registerApCommonCore(preference: prefs));
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    prefs.values.clear();
    prefs.failedRemoval = null;
    prefs.ignoredWrite = null;
    prefs.writes.clear();
    prefs.lists.clear();
    prefs.values[ApConstants.currentSemesterCode] = '1151';
    widgetCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          widgetCalls.add(call.method);
          return null;
        });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('a verified account reads only its own current semester', () async {
    course.save('1151'); // Installed by a version which stored no owner.
    expect(AccountCourseCache.loadCurrent('A'), isNull);
    await save('a', '1142');
    expect(widgetCalls, isEmpty);
    expect(AccountCourseCache.loadCurrent('A'), isNull);
    await save('a', '1151');
    expect(AccountCourseCache.loadCurrent(' A '), course);
    expect(AccountCourseCache.loadCurrent('B'), isNull);
    expect(widgetCalls, <String>['updateCourseWidget']);
  });

  test('malformed persisted JSON is ignored until a verified refresh', () {
    final String tag = AccountCourseCache.tag('A', '1151');
    final String key = '${ApConstants.packageName}.course_data_$tag';
    for (final String badJson in <String>['{', '[]']) {
      prefs.values[key] = badJson;
      expect(AccountCourseCache.loadCurrent('A'), isNull);
    }
  });

  test(
    'reading, refreshing, or logging out cannot claim legacy user data',
    () async {
      const String semester = '1151';
      CustomCourseData(
        courses: <Course>[
          course.courses.single.copyWith(
            code: 'custom_legacy',
            title: 'Unassigned',
          ),
        ],
      ).save(semester);
      const CourseNotifyData(
        lastId: 7,
        data: <CourseNotify>[
          CourseNotify(id: 7, weekday: 1, startTime: '08:00'),
        ],
      ).save(semester);
      final Map<String, String> legacy = Map<String, String>.of(prefs.values);

      for (final String account in <String>['A', 'B']) {
        final String key = AccountCourseCache.tag(account, semester);
        expect(CustomCourseData.load(key).courses, isEmpty);
        expect(CourseNotifyData.load(key).data, isEmpty);
        await save(account, semester);
        expect(
          AccountCourseCache.loadCurrent(account)?.courses,
          course.courses,
        );
        await AccountCourseCache.logout(account);
      }
      expect(prefs.values, legacy);
    },
  );

  test(
    'first verified account adopts known semester rows and keeps its edits',
    () async {
      final String own = AccountCourseCache.tag('A', '1151');
      final String other = AccountCourseCache.tag('B', '1151');
      final Course newCustom = course.courses.single.copyWith(
        code: 'custom_1',
        title: 'New title',
      );
      final Course oldCustom = newCustom.copyWith(title: 'Older title');
      final Course secondCustom = oldCustom.copyWith(code: 'custom_2');
      course.save('1151');
      course.save('1142');
      final CourseData newer = course.copyWith(courses: <Course>[newCustom]);
      newer.save(own);
      course.save(other);
      CustomCourseData(
        courses: <Course>[oldCustom, secondCustom, secondCustom],
      ).save('1151');
      CustomCourseData(courses: <Course>[oldCustom]).save('1142');
      CustomCourseData(courses: <Course>[newCustom]).save(own);
      CustomCourseData(courses: <Course>[secondCustom]).save(other);
      const CourseNotify reminder = CourseNotify(
        id: 8,
        weekday: 1,
        startTime: '09:00',
      );
      const CourseNotify added = CourseNotify(
        id: 11,
        weekday: 2,
        startTime: '10:00',
      );
      CourseNotifyData(
        lastId: 10,
        data: <CourseNotify>[reminder.copyWith(weekday: 3), added],
      ).save('1151');
      const CourseNotifyData(
        lastId: 9,
        data: <CourseNotify>[reminder],
      ).save(own);
      const String hidden = 'ap_common.course_invisible_';
      const String visible = 'ap_common.course_preferred_visible_';
      prefs.lists['${hidden}1151'] = <String>['old-hidden', 'edited'];
      prefs.lists['$visible$own'] = <String>['edited'];
      prefs.lists['${visible}1151'] = <String>['old-visible'];
      prefs.values[Constants.prefCourseData] = course.toRawJson();
      prefs.values['ap_common.custom_course_data_1131'] = '{broken';
      prefs.values['ap_common.course_notify_data_signed-out'] = 'leave alone';

      await Future.wait(<Future<void>>[
        AccountCourseCache.adoptLegacy(' a '),
        AccountCourseCache.adoptLegacy('B'),
      ]);
      expect(CourseData.load(own), newer);
      expect(CourseData.load(AccountCourseCache.tag('A', '1142')), course);
      expect(CourseData.load(AccountCourseCache.tag('A', 'latest')), course);
      expect(CourseData.load('1151'), isNull);
      expect(prefs.getKeys(), isNot(contains(Constants.prefCourseData)));
      expect(CustomCourseData.load(own).courses, <Course>[
        newCustom,
        secondCustom,
      ]);
      expect(
        CustomCourseData.load(AccountCourseCache.tag('A', '1142')).courses,
        <Course>[oldCustom],
      );
      expect(CustomCourseData.load('1151').courses, isEmpty);
      expect(CourseNotifyData.load(own).data, <CourseNotify>[reminder, added]);
      expect(CourseNotifyData.load(own).lastId, 11);
      expect(CourseNotifyData.load('1151').data, isEmpty);
      expect(prefs.lists['$hidden$own'], <String>['old-hidden']);
      expect(prefs.lists['$visible$own'], <String>['edited', 'old-visible']);
      expect(prefs.values['ap_common.custom_course_data_1131'], '{broken');
      expect(
        prefs.values['ap_common.course_notify_data_signed-out'],
        'leave alone',
      );
      expect(CourseData.load(other), course);
      expect(CustomCourseData.load(other).courses, <Course>[secondCustom]);
      expect(CourseData.load(AccountCourseCache.tag('B', '1142')), isNull);

      final int writes = prefs.writes.length;
      await AccountCourseCache.adoptLegacy('A');
      expect(prefs.writes, hasLength(writes));
    },
  );

  test(
    'a damaged destination is preserved and only the owner can resume',
    () async {
      final String own = AccountCourseCache.tag('A', '1141');
      final String destination = 'ap_common.custom_course_data_$own';
      prefs.values[destination] = '{"courses":true}';
      const String damagedReminder = 'ap_common.course_notify_data_1141';
      prefs.values[damagedReminder] = '{"old_schema":true}';
      CustomCourseData(courses: course.courses).save('1141');
      const CourseNotifyData(lastId: 6).save('1151');
      await AccountCourseCache.adoptLegacy('A');
      expect(prefs.values[destination], '{"courses":true}');
      expect(prefs.values[damagedReminder], '{"old_schema":true}');
      expect(CustomCourseData.load('1141').courses, course.courses);
      expect(
        CourseNotifyData.load(AccountCourseCache.tag('A', '1151')).lastId,
        6,
      );
      prefs.values[destination] = '{"courses":[]}';
      await AccountCourseCache.adoptLegacy('B');
      expect(CustomCourseData.load('1141').courses, course.courses);
      await AccountCourseCache.adoptLegacy('A');
      expect(CustomCourseData.load(own).courses, course.courses);
      expect(CustomCourseData.load('1141').courses, isEmpty);
    },
  );

  test(
    'logout purges official sources reserved by an incomplete claim',
    () async {
      final String own = AccountCourseCache.tag('A', '1151');
      final String destination = 'ap_common.course_data_$own';
      course.save('1151');
      course.save('1142');
      prefs.values[Constants.prefCourseData] = course.toRawJson();
      CustomCourseData(courses: course.courses).save('1151');
      const CourseNotifyData(lastId: 8).save('1151');
      await save('B', '1151');
      prefs.writes.clear();
      prefs.ignoredWrite = destination;
      await expectLater(AccountCourseCache.adoptLegacy('A'), throwsStateError);
      expect(prefs.writes, hasLength(2));
      expect(prefs.writes.last, destination);
      expect(prefs.values[prefs.writes.first], AccountCourseCache.tag('A', ''));
      await AccountCourseCache.clearOfficialForAccount('C');
      expect(CourseData.load('1151'), course);
      await AccountCourseCache.logout('A');
      expect(CourseData.load('1151'), isNull);
      expect(CourseData.load('1142'), isNull);
      expect(prefs.getKeys(), isNot(contains(Constants.prefCourseData)));
      expect(AccountCourseCache.loadCurrent('B'), course);
      expect(CustomCourseData.load('1151').courses, course.courses);
      expect(CourseNotifyData.load('1151').lastId, 8);
      await AccountCourseCache.adoptLegacy('B');
      expect(CustomCourseData.load('1151').courses, course.courses);
      prefs.ignoredWrite = null;
      await AccountCourseCache.adoptLegacy('A');
      expect(CourseData.load(own), isNull);
      expect(CustomCourseData.load(own).courses, course.courses);
      expect(CourseNotifyData.load(own).lastId, 8);
    },
  );

  test(
    'retry after source removal failure never duplicates custom courses',
    () async {
      final String own = AccountCourseCache.tag('A', '1151');
      CustomCourseData(courses: course.courses).save('1151');
      prefs.failedRemoval = 'ap_common.custom_course_data_1151';
      await expectLater(AccountCourseCache.adoptLegacy('A'), throwsStateError);
      expect(CustomCourseData.load(own).courses, course.courses);
      expect(CustomCourseData.load('1151').courses, course.courses);
      await AccountCourseCache.adoptLegacy('B');
      expect(
        CustomCourseData.load(AccountCourseCache.tag('B', '1151')).courses,
        isEmpty,
      );
      prefs.failedRemoval = null;
      await AccountCourseCache.adoptLegacy('A');
      expect(CustomCourseData.load(own).courses, course.courses);
      expect(CustomCourseData.load('1151').courses, isEmpty);
    },
  );

  test(
    'failed initial owner write reserves the first claimant on retry',
    () async {
      course.save('1151');
      prefs.ignoredWrite = 'nsysu.legacy_course_claim_v1';
      await expectLater(AccountCourseCache.adoptLegacy('A'), throwsStateError);
      expect(AccountCourseCache.loadCurrent('A'), isNull);
      expect(CourseData.load('1151'), course);
      await AccountCourseCache.logout('A');
      expect(CourseData.load('1151'), course);
      prefs.ignoredWrite = null;
      await AccountCourseCache.adoptLegacy('B');
      expect(AccountCourseCache.loadCurrent('B'), isNull);
      await AccountCourseCache.adoptLegacy('A');
      expect(AccountCourseCache.loadCurrent('A'), course);
    },
  );

  test(
    'global notification cancellation clears every reminder tag only',
    () async {
      final String a = AccountCourseCache.tag('A', '1151');
      final String b = AccountCourseCache.tag('B', '1142');
      for (final String key in <String>[a, b, '1151', 'signed-out']) {
        const CourseNotifyData(lastId: 9).save(key);
      }
      CustomCourseData(courses: course.courses).save(a);
      await save('A', '1151');
      final _Notifications notifications = _Notifications();
      await AccountCourseCache.clearAllNotifications(notifications);
      expect(notifications.cancellations, 1);
      for (final String key in <String>[a, b, '1151', 'signed-out']) {
        expect(CourseNotifyData.load(key).lastId, CourseNotifyData.initialId);
      }
      expect(CustomCourseData.load(a).courses, course.courses);
      expect(CourseData.load(a), course);
    },
  );

  test(
    'failed platform cancellation preserves saved reminder records',
    () async {
      final String tag = AccountCourseCache.tag('A', '1151');
      const CourseNotifyData(lastId: 8).save(tag);
      await expectLater(
        AccountCourseCache.clearAllNotifications(_Notifications(fail: true)),
        throwsStateError,
      );
      expect(CourseNotifyData.load(tag).lastId, 8);
    },
  );

  test(
    'logout clears owner semesters and retains readable unclaimed rows',
    () async {
      course.save('1151');
      await save('A', '1142');
      await save('A', '1151');
      await save('B', '1151');
      final String ownTag = AccountCourseCache.tag('A', '1151');
      CustomCourseData(courses: course.courses).save(ownTag);
      const CourseNotifyData(lastId: 9).save(ownTag);

      await AccountCourseCache.logout('A');
      expect(CourseData.load('1151'), course);
      expect(CourseData.load(AccountCourseCache.tag('A', '1142')), isNull);
      expect(AccountCourseCache.loadCurrent('A'), isNull);
      expect(AccountCourseCache.loadCurrent('B'), course);
      expect(CustomCourseData.load(ownTag).courses, course.courses);
      expect(CourseNotifyData.load(ownTag).lastId, 9);
      expect(widgetCalls.last, 'clearCourseWidget');
    },
  );

  test(
    'partially failed logout clears other semesters and the widget',
    () async {
      await save('A', '1151');
      await save('A', '1142');
      await save('B', '1151');
      final String tag = AccountCourseCache.tag('A', '1151');
      prefs.failedRemoval = '${ApConstants.packageName}.course_data_$tag';
      await expectLater(AccountCourseCache.logout('A'), throwsStateError);
      expect(CourseData.load(AccountCourseCache.tag('A', '1142')), isNull);
      expect(AccountCourseCache.loadCurrent('A'), course);
      expect(AccountCourseCache.loadCurrent('B'), course);
      expect(widgetCalls.last, 'clearCourseWidget');
      prefs.failedRemoval = null;
      await AccountCourseCache.logout('A');
      expect(AccountCourseCache.loadCurrent('A'), isNull);
      expect(AccountCourseCache.loadCurrent('B'), course);
    },
  );

  test('retry for A preserves the active B widget and its refresh', () async {
    final String own = AccountCourseCache.tag('A', '1151');
    await save('A', '1151');
    prefs.failedRemoval = 'ap_common.course_data_$own';
    await expectLater(AccountCourseCache.logout('A'), throwsStateError);
    final bool Function() bRefresh = AccountCourseCache.beginRefresh(
      'B',
      '1151',
    );
    await save('B', '1151', isCurrent: bRefresh);
    final List<String> before = List<String>.of(widgetCalls);
    prefs.failedRemoval = null;
    final bool Function() oldRefresh = AccountCourseCache.beginRefresh(
      'A',
      '1151',
    );
    await AccountCourseCache.clearOfficialForAccount('A');
    expect(oldRefresh(), isFalse);
    expect(AccountCourseCache.loadCurrent('A'), isNull);
    expect(AccountCourseCache.loadCurrent('B'), course);
    expect(bRefresh(), isTrue);
    expect(widgetCalls, before);
    expect(widgetCalls.last, 'updateCourseWidget');
  });

  test(
    'logout drains a pending widget write and rejects the stale result',
    () async {
      final Completer<void> started = Completer<void>();
      final Completer<void> finish = Completer<void>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            widgetCalls.add(call.method);
            if (call.method == 'updateCourseWidget') {
              started.complete();
              await finish.future;
            }
            return null;
          });
      bool current = true;
      final Future<void> writing = save('A', '1151', isCurrent: () => current);
      await started.future;
      current = false;
      final Future<void> cleared = AccountCourseCache.logout('A');
      final Future<void> lateResponse = save(
        'A',
        '1151',
        isCurrent: () => current,
      );
      finish.complete();
      await Future.wait<void>(<Future<void>>[writing, cleared, lateResponse]);
      expect(AccountCourseCache.loadCurrent('A'), isNull);
      expect(widgetCalls, <String>['updateCourseWidget', 'clearCourseWidget']);
    },
  );
}
