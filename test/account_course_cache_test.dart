import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';

class _Preferences extends Fake implements PreferenceUtil {
  final Map<String, String> values = <String, String>{};

  @override
  String getString(String key, String defaultValue) =>
      values[key] ?? defaultValue;

  @override
  Future<void> setString(String key, String data) async => values[key] = data;

  @override
  Set<String> getKeys() => values.keys.toSet();

  @override
  Future<bool> remove(String key) async => values.remove(key) != null;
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
    'logout clears all official semesters for the owner and legacy rows',
    () async {
      course.save('1151');
      await save('A', '1142');
      await save('A', '1151');
      await save('B', '1151');
      final String ownTag = AccountCourseCache.tag('A', '1151');
      CustomCourseData(courses: course.courses).save(ownTag);
      const CourseNotifyData(lastId: 9).save(ownTag);

      await AccountCourseCache.logout('A');
      expect(CourseData.load('1151'), isNull);
      expect(CourseData.load(AccountCourseCache.tag('A', '1142')), isNull);
      expect(AccountCourseCache.loadCurrent('A'), isNull);
      expect(AccountCourseCache.loadCurrent('B'), course);
      expect(CustomCourseData.load(ownTag).courses, course.courses);
      expect(CourseNotifyData.load(ownTag).lastId, 9);
      expect(widgetCalls.last, 'clearCourseWidget');
    },
  );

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
