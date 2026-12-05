import 'package:ap_common/ap_common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/utils/preference_migrations.dart';

void main() {
  test(
    'pre-700 cleanup preserves readable timetables until first login',
    () async {
      final _MigrationPreferences preferences = _MigrationPreferences()
        ..ignoreWrite = false;
      final String raw = CourseData.empty().toRawJson();
      preferences.official.addAll(<String, String>{
        Constants.prefCourseData: raw,
        'ap_common.course_data_1142': raw,
        'ap_common.course_data_1151': '{old',
        'ap_common.custom_course_data_1142': 'custom',
        'ap_common.course_data_account-v1.other.1151': 'other',
      });
      await migratePreferences(preferences, currentBuild: 20101);
      expect(preferences.official[Constants.prefCourseData], raw);
      expect(preferences.official['ap_common.course_data_1142'], raw);
      expect(
        preferences.official,
        isNot(contains('ap_common.course_data_1151')),
      );
      expect(
        preferences.official['ap_common.custom_course_data_1142'],
        'custom',
      );
      expect(
        preferences.official['ap_common.course_data_account-v1.other.1151'],
        'other',
      );
    },
  );

  test('silent build-marker failure is surfaced and can be retried', () async {
    final _MigrationPreferences preferences = _MigrationPreferences();
    await expectLater(
      migratePreferences(preferences, currentBuild: 701),
      throwsStateError,
    );
    expect(preferences.build, '699');
    preferences.ignoreWrite = false;
    await migratePreferences(preferences, currentBuild: 701);
    expect(preferences.build, '701');
    final int removals = preferences.removals;
    await migratePreferences(preferences, currentBuild: 701);
    expect(preferences.removals, removals);
    expect(preferences.writes, 2);
  });
}

class _MigrationPreferences implements PreferenceUtil {
  String build = '699';
  bool ignoreWrite = true;
  int writes = 0;
  int removals = 0;
  final Map<String, String> official = <String, String>{
    Constants.prefCourseData: 'unsupported old format',
  };

  @override
  String getString(String key, String defaultValue) {
    return key == Constants.prefCurrentBuild
        ? build
        : official[key] ?? defaultValue;
  }

  @override
  Set<String> getKeys() => <String>{
    ...official.keys,
    ApConstants.showCourseSearchButton,
  };

  @override
  Future<bool> remove(String key) async {
    removals++;
    return official.remove(key) != null;
  }

  @override
  Future<void> setString(String key, String data) async {
    expect(key, Constants.prefCurrentBuild);
    writes++;
    if (!ignoreWrite) build = data;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
