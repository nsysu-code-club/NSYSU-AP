import 'package:ap_common/ap_common.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/utils/legacy_course_adoption.dart';

/// Runs migrations introduced after the last successfully initialized build.
Future<void> migratePreferences(
  PreferenceUtil preferences, {
  required int currentBuild,
}) async {
  const int legacyCourseMigrationBuild = 700;
  final int previousBuild =
      int.tryParse(preferences.getString(Constants.prefCurrentBuild, '')) ?? 0;

  if (previousBuild >= currentBuild) {
    return;
  }

  if (previousBuild < legacyCourseMigrationBuild) {
    // The package's migrateFrom0_10 uses contains('course_data'), which also
    // deletes custom courses. Keep readable official rows for first login.
    final Set<String> keys = preferences.getKeys();
    for (final String key in keys) {
      if (LegacyCourseAdoption.isObsoleteOfficial(preferences, key)) {
        if (await preferences.remove(key) != true) {
          throw StateError('Could not remove legacy course cache');
        }
      }
    }
    // Keep the user's current setting if the old migration already ran.
    if (!keys.contains(ApConstants.showCourseSearchButton)) {
      final bool showCourseSearchButton = preferences.getBool(
        Constants.prefIsShowCourseSearchButton,
        true,
      );
      await preferences.setBool(
        ApConstants.showCourseSearchButton,
        showCourseSearchButton,
      );
      final bool wasWritten =
          preferences.getKeys().contains(ApConstants.showCourseSearchButton) &&
          preferences.getBool(
                ApConstants.showCourseSearchButton,
                !showCourseSearchButton,
              ) ==
              showCourseSearchButton;
      if (!wasWritten) {
        throw StateError('Could not migrate course-search preference');
      }
    }
  }

  // Written last so an interrupted migration can retry on the next launch.
  await preferences.setString(
    Constants.prefCurrentBuild,
    currentBuild.toString(),
  );
  if (preferences.getString(Constants.prefCurrentBuild, '') !=
      currentBuild.toString()) {
    throw StateError('Could not persist migration build marker');
  }
}
