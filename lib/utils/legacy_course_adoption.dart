import 'dart:convert';
import 'dart:math' as math;

import 'package:ap_common/ap_common.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/utils/preference_writes.dart';

/// One upgrade per installation. Only the verified account's hash is stored.
class LegacyCourseAdoption {
  static const String _claim = 'nsysu.legacy_course_claim_v1';
  static const String _official = '${ApConstants.packageName}.course_data_';
  static const String _custom =
      '${ApConstants.packageName}.custom_course_data_';
  static const String _reminders =
      '${ApConstants.packageName}.course_notify_data_';
  static const String _hidden = '${ApConstants.packageName}.course_invisible_';
  static const String _visible =
      '${ApConstants.packageName}.course_preferred_visible_';
  static final RegExp _semester = RegExp(r'^(?:[0-9]{3,4}|latest)$');
  // If even the claim write fails, keep the first claimant for this process.
  static final Expando<String> _unwrittenClaim = Expando<String>();

  static bool hasPendingClaim(PreferenceUtil prefs, String owner) =>
      _read(() => prefs.getString(_claim, '')) == owner;

  static bool isLegacyOfficialKey(String key) =>
      key == Constants.prefCourseData ||
      (key.startsWith(_official) &&
          _semester.hasMatch(key.substring(_official.length)));

  static bool isObsoleteOfficial(PreferenceUtil prefs, String key) =>
      isLegacyOfficialKey(key) && _readOfficial(prefs, key) == null;

  // ap_common decodes persisted JSON with casts. Wrong field types and invalid
  // JSON are both unreadable rows; storage exceptions must continue to surface.
  static T? _read<T>(T Function() load) {
    try {
      return load();
    } catch (error) {
      if (error is TypeError || error is FormatException) return null;
      rethrow;
    }
  }

  static String? _readOfficial(PreferenceUtil prefs, String key) => _read(() {
    final String raw = prefs.getString(key, '');
    CourseData.fromRawJson(raw);
    return raw;
  });

  /// The caller serializes this with other adoptions, cache writes and logout.
  static Future<void> run(PreferenceUtil prefs, String owner) async {
    final String claim = prefs.getString(_claim, '');
    if (claim.isNotEmpty && claim != owner) return;
    if (claim.isEmpty) {
      final String first = _unwrittenClaim[prefs] ?? owner;
      _unwrittenClaim[prefs] = first;
      // A second account may persist the original claim, but cannot import it.
      await PreferenceWrites.setString(prefs, _claim, first);
      _unwrittenClaim[prefs] = null;
      if (first != owner) return;
    }

    bool complete = true;
    final Set<String> keys = prefs.getKeys();
    for (final String prefix in <String>[
      _official,
      _custom,
      _reminders,
      _hidden,
      _visible,
    ]) {
      for (final String source in keys.where(
        (String k) => k.startsWith(prefix),
      )) {
        final String semester = source.substring(prefix.length);
        if (!_semester.hasMatch(semester)) continue;
        final String destination = '$prefix$owner$semester';
        if (prefix == _hidden || prefix == _visible) {
          final String opposite = prefix == _hidden ? _visible : _hidden;
          final List<String>? merged = _read(() {
            final List<String> existing = prefs.getStringList(
              destination,
              const <String>[],
            );
            final List<String> contrary = prefs.getStringList(
              '$opposite$owner$semester',
              const <String>[],
            );
            final List<String> legacy = prefs.getStringList(
              source,
              const <String>[],
            );
            return <String>{
              ...existing,
              ...legacy.where((String code) => !contrary.contains(code)),
            }.toList();
          });
          if (merged == null) {
            complete = false;
            continue;
          }
          await PreferenceWrites.setStringList(prefs, destination, merged);
        } else if (prefix == _official) {
          if (!await _copyOfficial(prefs, source, destination)) {
            complete = false;
            continue;
          }
        } else {
          final String? value = _read(
            () => prefix == _custom
                ? _mergeCustom(prefs, source, destination)
                : _mergeReminders(prefs, source, destination),
          );
          if (value == null) {
            complete = false;
            continue;
          }
          await PreferenceWrites.setString(prefs, destination, value);
        }
        await PreferenceWrites.remove(prefs, source);
      }
    }
    // The old global key had no semester. Keep a readable copy under `latest`
    // without overriding a dated semester or an explicitly tagged `latest`.
    if (keys.contains(Constants.prefCourseData)) {
      if (await _copyOfficial(
        prefs,
        Constants.prefCourseData,
        '$_official$owner${ApConstants.semesterLatest}',
      )) {
        await PreferenceWrites.remove(prefs, Constants.prefCourseData);
      } else {
        complete = false;
      }
    }
    if (complete) {
      await PreferenceWrites.setString(prefs, _claim, 'done:$owner');
    }
  }

  static Future<bool> _copyOfficial(
    PreferenceUtil prefs,
    String source,
    String destination,
  ) async {
    final String? raw = _readOfficial(prefs, source);
    if (raw == null) return false;
    await PreferenceWrites.setString(
      prefs,
      destination,
      _readOfficial(prefs, destination) ?? raw,
    );
    return true;
  }

  static String _mergeCustom(
    PreferenceUtil prefs,
    String source,
    String destination,
  ) {
    List<Course> read(String key) {
      final Map<String, dynamic> data =
          jsonDecode(prefs.getString(key, '{"courses":[]}'))
              as Map<String, dynamic>;
      return (data['courses'] as List<dynamic>)
          .map((dynamic item) => Course.fromJson(item as Map<String, dynamic>))
          .toList();
    }

    final List<Course> courses = read(destination);
    final Set<String> codes = courses.map((Course item) => item.code).toSet();
    courses.addAll(read(source).where((Course item) => codes.add(item.code)));
    return jsonEncode(<String, dynamic>{
      'courses': courses.map((Course c) => c.toJson()).toList(),
    });
  }

  static String _mergeReminders(
    PreferenceUtil prefs,
    String source,
    String destination,
  ) {
    CourseNotifyData read(String key) {
      final Map<String, dynamic> data =
          jsonDecode(prefs.getString(key, '{"data":[]}'))
              as Map<String, dynamic>;
      if (data['data'] is! List<dynamic>) {
        throw const FormatException('Invalid reminder records');
      }
      return CourseNotifyData.fromJson(data);
    }

    final CourseNotifyData existing = read(destination);
    final CourseNotifyData old = read(source);
    final Set<int> ids = existing.data
        .map((CourseNotify row) => row.id)
        .toSet();
    final List<CourseNotify> merged = <CourseNotify>[
      ...existing.data,
      ...old.data.where((CourseNotify row) => ids.add(row.id)),
    ];
    final int last = ids.fold(math.max(existing.lastId, old.lastId), math.max);
    return existing.copyWith(data: merged, lastId: last).toRawJson();
  }
}
