import 'package:ap_common/ap_common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/utils/preference_migrations.dart';

import 'support/fake_school.dart';

void main() {
  const String remember = 'pref_remember_password';
  const String password = Constants.prefPassword;

  test(
    'legacy opt-out clears only the old password, even on the same build',
    () async {
      final FakeLoginPreferences prefs = FakeLoginPreferences();
      prefs.values
        ..[Constants.prefCurrentBuild] = '20102'
        ..[remember] = false;
      await migratePreferences(prefs, currentBuild: 20102);
      expect(prefs.values, isNot(contains(password)));
      expect(prefs.values, isNot(contains(remember)));
      expect(prefs.values[Constants.prefUsername], 'B1');

      await prefs.setStringSecurity(password, 'new password');
      await migratePreferences(prefs, currentBuild: 20103);
      expect(prefs.getStringSecurity(password, ''), 'new password');
    },
  );

  test('retain the opt-out until password removal succeeds', () async {
    final FakeLoginPreferences prefs = FakeLoginPreferences();
    prefs.values[remember] = false;
    prefs.rejectedKey = password;
    await expectLater(
      migratePreferences(prefs, currentBuild: 20102),
      throwsStateError,
    );
    expect(prefs.values[remember], isFalse);
    prefs.rejectedKey = null;
    await migratePreferences(prefs, currentBuild: 20102);
    expect(prefs.values, isNot(contains(password)));
  });

  for (final bool? enabled in <bool?>[true, null]) {
    test(
      'preserve saved password with legacy remember setting $enabled',
      () async {
        final FakeLoginPreferences prefs = FakeLoginPreferences();
        if (enabled != null) prefs.values[remember] = enabled;
        await migratePreferences(prefs, currentBuild: 20102);
        expect(prefs.getStringSecurity(password, ''), 'test');
      },
    );
  }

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

  @override
  String getString(String key, String defaultValue) {
    expect(key, Constants.prefCurrentBuild);
    return build;
  }

  @override
  Set<String> getKeys() => <String>{
    Constants.prefCourseData,
    ApConstants.showCourseSearchButton,
  };

  @override
  Future<bool> remove(String key) async {
    expect(key, Constants.prefCourseData);
    removals++;
    return true;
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
