import 'package:ap_common/ap_common.dart';
import 'package:nsysu_ap/config/constants.dart';

TimeCodeConfig courseTimeConfig() {
  try {
    final String raw = PreferenceUtil.instance.getString(
      Constants.timeCodeConfig,
      '',
    );
    if (raw.isNotEmpty) return TimeCodeConfig.fromRawJson(raw);
  } catch (_) {
    // A damaged or outdated Remote Config value must not block the timetable.
  }
  return TimeCodeConfig.fromRawJson(defaultTimeCodeConfigJson);
}

/// Fallback when Remote Config has not supplied a timetable yet.
const String defaultTimeCodeConfigJson = '''
{"timeCodes":[
  {"title": "A", "startTime": "7:00", "endTime": "7:50"},
  {"title": "1", "startTime": "8:10", "endTime": "9:00"},
  {"title": "2", "startTime": "9:10", "endTime": "10:00"},
  {"title": "3", "startTime": "10:10", "endTime": "11:00"},
  {"title": "4", "startTime": "11:10", "endTime": "12:00"},
  {"title": "B", "startTime": "12:10", "endTime": "13:00"},
  {"title": "5", "startTime": "13:10", "endTime": "14:00"},
  {"title": "6", "startTime": "14:10", "endTime": "15:00"},
  {"title": "7", "startTime": "15:10", "endTime": "16:00"},
  {"title": "8", "startTime": "16:10", "endTime": "17:00"},
  {"title": "9", "startTime": "17:10", "endTime": "18:00"},
  {"title": "C", "startTime": "18:20", "endTime": "19:10"},
  {"title": "D", "startTime": "19:15", "endTime": "20:05"},
  {"title": "E", "startTime": "20:10", "endTime": "21:00"},
  {"title": "F", "startTime": "21:05", "endTime": "21:55"}
]}
''';
