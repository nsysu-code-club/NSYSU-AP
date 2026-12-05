import 'package:ap_common/ap_common.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'logout retries a rejected native deletion after an optimistic removal',
    () async {
      const MethodChannel storage = MethodChannel(
        'plugins.flutter.io/shared_preferences',
      );
      const MethodChannel widgets = MethodChannel('ap_common_plugin');
      final TestDefaultBinaryMessenger messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final ApPreferenceUtil preferences = ApPreferenceUtil();
      String key(String account, String semester) =>
          'ap_common.course_data_${AccountCourseCache.tag(account, semester)}';
      final String rejectedKey = key('A', '1151');
      final String archivedKey = key('A', '1142');
      final String otherKey = key('B', '1151');
      final String raw = CourseData.empty().toRawJson();
      final Map<String, String> disk = <String, String>{
        for (final String k in <String>[rejectedKey, archivedKey, otherKey])
          'flutter.$k': raw,
      };
      bool reject = true;
      final List<String> widgetCalls = <String>[];
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      messenger.setMockMethodCallHandler(storage, (MethodCall call) async {
        if (call.method == 'getAll') return Map<String, String>.of(disk);
        if (call.method == 'remove') {
          final String nativeKey =
              (call.arguments as Map<Object?, Object?>)['key']! as String;
          if (reject && nativeKey == 'flutter.$rejectedKey') {
            // Exercise SharedPreferences' actual in-memory cache before the
            // platform reports that the operation failed on disk.
            expect(preferences.getKeys(), isNot(contains(rejectedKey)));
            return false;
          }
          return disk.remove(nativeKey) != null;
        }
        fail('Unexpected preferences operation: ${call.method}');
      });
      messenger.setMockMethodCallHandler(widgets, (MethodCall call) async {
        widgetCalls.add(call.method);
        return null;
      });
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        messenger.setMockMethodCallHandler(storage, null);
        messenger.setMockMethodCallHandler(widgets, null);
      });
      await preferences.init(
        key: encrypt.Key.fromLength(32),
        iv: encrypt.IV.fromLength(16),
      );
      registerApCommonCore(preference: preferences);
      await expectLater(AccountCourseCache.logout('A'), throwsStateError);
      expect(preferences.getKeys(), contains(rejectedKey));
      expect(preferences.getKeys(), isNot(contains(archivedKey)));
      expect(
        disk.keys,
        unorderedEquals(<String>['flutter.$rejectedKey', 'flutter.$otherKey']),
      );
      expect(widgetCalls, <String>['clearCourseWidget']);
      reject = false;
      await AccountCourseCache.logout('A');
      expect(preferences.getKeys(), <String>{otherKey});
      expect(disk.keys, <String>['flutter.$otherKey']);
      expect(widgetCalls, <String>['clearCourseWidget', 'clearCourseWidget']);
    },
  );
}
