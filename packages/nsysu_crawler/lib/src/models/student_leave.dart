import 'dart:convert';
import 'dart:typed_data';

import 'package:characters/characters.dart';
import 'package:nsysu_crawler/src/utils/student_leave.dart';

export 'package:nsysu_crawler/src/utils/student_leave.dart' show leaveTime;

class StudentLeaveSemester {
  const StudentLeaveSemester({required this.schoolYear, required this.semester})
    : assert(semester == 1 || semester == 2);

  final int schoolYear;
  final int semester;

  String get code => '$schoolYear$semester';

  StudentLeaveSemester get previous => semester == 2
      ? StudentLeaveSemester(schoolYear: schoolYear, semester: 1)
      : StudentLeaveSemester(schoolYear: schoolYear - 1, semester: 2);

  factory StudentLeaveSemester.current({DateTime? now}) {
    final DateTime date = now ?? DateTime.now();
    final int rocYear = date.year - 1911;
    if (date.month >= 8) {
      return StudentLeaveSemester(schoolYear: rocYear, semester: 1);
    }
    if (date.month == 1) {
      return StudentLeaveSemester(schoolYear: rocYear - 1, semester: 1);
    }
    return StudentLeaveSemester(schoolYear: rocYear - 1, semester: 2);
  }

  static List<StudentLeaveSemester> recent({int count = 8, DateTime? now}) {
    assert(count > 0);
    final List<StudentLeaveSemester> semesters = <StudentLeaveSemester>[];
    StudentLeaveSemester semester = StudentLeaveSemester.current(now: now);
    for (int index = 0; index < count; index++) {
      semesters.add(semester);
      semester = semester.previous;
    }
    return semesters;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StudentLeaveSemester &&
          schoolYear == other.schoolYear &&
          semester == other.semester;

  @override
  int get hashCode => Object.hash(schoolYear, semester);
}

class StudentLeaveType {
  const StudentLeaveType({required this.code, required this.name});

  final String code;
  final String name;

  static const List<StudentLeaveType> values = <StudentLeaveType>[
    StudentLeaveType(code: '11', name: '公假'),
    StudentLeaveType(code: '12', name: '事假'),
    StudentLeaveType(code: '13', name: '病假'),
    StudentLeaveType(code: '14', name: '喪假'),
    StudentLeaveType(code: '15', name: '生理假'),
    StudentLeaveType(code: '16', name: '婚假'),
    StudentLeaveType(code: '17', name: '產假'),
    StudentLeaveType(code: '18', name: '家庭照顧假'),
    StudentLeaveType(code: '19', name: '其他'),
    StudentLeaveType(code: '20', name: '心理不適'),
    StudentLeaveType(code: '21', name: '新冠肺炎相關'),
    StudentLeaveType(code: '22', name: '原住民族歲時祭儀'),
  ];
}

enum StudentLeaveRequestIssue {
  invalidLeaveClass,
  invalidLeaveType,
  invalidDateRange,
  invalidTime,
  emptyReason,
  reasonTooLong,
  invalidAttachment,
  emptyAttachment,
  attachmentTooLarge,
}

class StudentLeaveFormConstraints {
  StudentLeaveFormConstraints({
    required List<StudentLeaveType> leaveTypes,
    required this.firstStartDate,
    required this.lastStartDate,
    required this.firstEndDate,
    required this.lastEndDate,
    required List<String> startTimes,
    required List<String> endTimes,
    required this.maxReasonLength,
    this.reasonLengthInCodeUnits = true,
    required List<String> allowedAttachmentExtensions,
    required this.maxAttachmentBytes,
  }) : leaveTypes = List<StudentLeaveType>.unmodifiable(leaveTypes),
       startTimes = List<String>.unmodifiable(startTimes),
       endTimes = List<String>.unmodifiable(endTimes),
       allowedAttachmentExtensions = List<String>.unmodifiable(
         allowedAttachmentExtensions.map(
           (String value) => value.trim().toLowerCase(),
         ),
       ) {
    if (this.leaveTypes.isEmpty) {
      throw ArgumentError.value(leaveTypes, 'leaveTypes', 'must not be empty');
    }
    if (firstStartDate.isAfter(lastStartDate) ||
        firstEndDate.isAfter(lastEndDate) ||
        firstStartDate.isAfter(lastEndDate) ||
        lastStartDate.isAfter(lastEndDate)) {
      throw ArgumentError('Invalid student leave date range');
    }
    if (this.startTimes.isEmpty ||
        this.endTimes.isEmpty ||
        !this.startTimes.every(isLeaveTime) ||
        !this.endTimes.every(isLeaveTime)) {
      throw ArgumentError('Invalid student leave time options');
    }
    if (startsOn(firstStartDate).isEmpty) {
      throw ArgumentError('Student leave period has no valid end time');
    }
    if (maxReasonLength <= 0 || maxAttachmentBytes <= 0) {
      throw ArgumentError('Student leave limits must be positive');
    }
    if (this.allowedAttachmentExtensions.isEmpty ||
        this.allowedAttachmentExtensions.any(
          (String value) => !RegExp(r'^[a-z0-9]{1,10}$').hasMatch(value),
        )) {
      throw ArgumentError('Invalid attachment extension allowlist');
    }
  }

  final List<StudentLeaveType> leaveTypes;
  final DateTime firstStartDate;
  final DateTime lastStartDate;
  final DateTime firstEndDate;
  final DateTime lastEndDate;
  final List<String> startTimes;
  final List<String> endTimes;
  final int maxReasonLength;
  final bool reasonLengthInCodeUnits;
  final List<String> allowedAttachmentExtensions;
  final int maxAttachmentBytes;

  // HTML maxlength uses UTF-16. A plain 字 hint counts visible characters.
  int reasonLength(String text) =>
      reasonLengthInCodeUnits ? text.length : text.characters.length;

  StudentLeaveRequestIssue? validate(
    StudentLeaveRequest request, {
    int? attachmentSizeBytes,
  }) {
    if (request.leaveClass != '1') {
      return StudentLeaveRequestIssue.invalidLeaveClass;
    }
    if (!leaveTypes.any(
      (StudentLeaveType type) => type.code == request.type.code,
    )) {
      return StudentLeaveRequestIssue.invalidLeaveType;
    }

    if (!_inRange(request.startDateTime, firstStartDate, lastStartDate) ||
        !_inRange(request.endDateTime, firstEndDate, lastEndDate) ||
        !_minute(request.endDateTime).isAfter(_minute(request.startDateTime))) {
      return StudentLeaveRequestIssue.invalidDateRange;
    }
    if (!startTimes.contains(leaveTime(request.startDateTime)) ||
        !endTimes.contains(leaveTime(request.endDateTime))) {
      return StudentLeaveRequestIssue.invalidTime;
    }

    final String reason = request.reason.trim();
    if (reason.isEmpty) return StudentLeaveRequestIssue.emptyReason;
    if (reasonLength(reason) > maxReasonLength) {
      return StudentLeaveRequestIssue.reasonTooLong;
    }

    final StudentLeaveAttachment? attachment = request.attachment;
    if (attachment == null) return null;
    if (!attachment.hasData || !allowsAttachmentFileName(attachment.fileName)) {
      return StudentLeaveRequestIssue.invalidAttachment;
    }
    final int? size = attachmentSizeBytes ?? attachment.bytes?.length;
    if (size != null && size <= 0) {
      return StudentLeaveRequestIssue.emptyAttachment;
    }
    if (size != null && size > maxAttachmentBytes) {
      return StudentLeaveRequestIssue.attachmentTooLarge;
    }
    return null;
  }

  bool allowsAttachmentFileName(String fileName) {
    final String normalizedName = fileName.trim();
    if (normalizedName.isEmpty ||
        normalizedName.contains('/') ||
        normalizedName.contains(r'\')) {
      return false;
    }
    final int extensionSeparator = normalizedName.lastIndexOf('.');
    if (extensionSeparator <= 0 ||
        extensionSeparator == normalizedName.length - 1) {
      return false;
    }
    final String extension = normalizedName
        .substring(extensionSeparator + 1)
        .toLowerCase();
    return allowedAttachmentExtensions.contains(extension);
  }

  // SIS receives wall-clock dates and HH:mm, with no zone or seconds.
  static DateTime _minute(DateTime value) =>
      DateTime(value.year, value.month, value.day, value.hour, value.minute);

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime _at(DateTime day, String time) => DateTime(
    day.year,
    day.month,
    day.day,
    int.parse(time.substring(0, 2)),
    int.parse(time.substring(3)),
  );

  late final DateTime _latestEnd = endTimes
      .map((String time) => _at(lastEndDate, time))
      .reduce((DateTime a, DateTime b) => a.isAfter(b) ? a : b);

  // Keep the order provided by SIS, even for unsorted time options.
  Iterable<DateTime> startsOn(DateTime day) => startTimes
      .map((String time) => _at(day, time))
      .where(
        (DateTime value) =>
            _inRange(value, firstStartDate, lastStartDate) &&
            value.isBefore(_latestEnd),
      );

  Iterable<DateTime> endsOn(DateTime day, DateTime start) => endTimes
      .map((String time) => _at(day, time))
      .where(
        (DateTime end) =>
            _inRange(end, firstEndDate, lastEndDate) && end.isAfter(start),
      );

  static bool _inRange(DateTime value, DateTime first, DateTime last) {
    final DateTime day = _dateOnly(value);
    return !day.isBefore(_dateOnly(first)) && !day.isAfter(_dateOnly(last));
  }

  DateTime firstEndDay(DateTime start) =>
      _dateOnly(start.isBefore(firstEndDate) ? firstEndDate : start);

  // A start chosen from startsOn always has at least one possible end.
  DateTime nextEnd(DateTime start) {
    if (!start.isBefore(_latestEnd)) throw ArgumentError.value(start, 'start');
    final DateTime day = firstEndDay(start);
    return endsOn(day, start).firstOrNull ??
        _at(DateTime(day.year, day.month, day.day + 1), endTimes.first);
  }
}

class StudentLeaveRecord {
  const StudentLeaveRecord({
    required this.number,
    required this.schoolYear,
    required this.semester,
    required this.category,
    required this.dateRange,
    required this.tutorStatus,
    required this.chairStatus,
    required this.instructorStatus,
    required this.proofText,
    this.proofUrl,
    this.printUrl,
    this.canDelete = false,
  });

  final String number;
  final String schoolYear;
  final String semester;
  final String category;
  final String dateRange;
  final String tutorStatus;
  final String chairStatus;
  final String instructorStatus;
  final String proofText;
  final String? proofUrl;
  final String? printUrl;
  final bool canDelete;
}

enum StudentLeaveReviewStatus { approved, pending, rejected, noReview, unknown }

StudentLeaveReviewStatus resolveStudentLeaveReviewStatus(String value) {
  final String status = value.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
  // Test negative/partial labels before their positive substrings.
  if (RegExp(
    '免審核|不需審核|無需審核|不須確認|不需確認|免確認|noreview|notrequired|exempt',
  ).hasMatch(status)) {
    return StudentLeaveReviewStatus.noReview;
  }
  if (RegExp(
    '退|拒|[未不](通過|核准|核可)|未完成|失敗|(not|un|dis)approved|'
    'notpassed|notcompleted|reject|declined|failed|denied',
  ).hasMatch(status)) {
    return StudentLeaveReviewStatus.rejected;
  }
  if (RegExp(
    '未確認|未審核|審核中|待|pending|unconfirmed|notconfirmed',
  ).hasMatch(status)) {
    return StudentLeaveReviewStatus.pending;
  }
  if (RegExp('已確認|通過|核准|完成|approved|confirmed').hasMatch(status)) {
    return StudentLeaveReviewStatus.approved;
  }
  return StudentLeaveReviewStatus.unknown;
}

StudentLeaveReviewStatus resolveStudentLeaveOverallStatus(
  StudentLeaveRecord record,
) {
  final Set<StudentLeaveReviewStatus> statuses = <String>[
    record.tutorStatus,
    record.chairStatus,
    record.instructorStatus,
  ].map(resolveStudentLeaveReviewStatus).toSet();
  return const <StudentLeaveReviewStatus>[
    StudentLeaveReviewStatus.rejected,
    StudentLeaveReviewStatus.pending,
    StudentLeaveReviewStatus.unknown,
    StudentLeaveReviewStatus.approved,
    StudentLeaveReviewStatus.noReview,
  ].firstWhere(statuses.contains);
}

class StudentLeaveRequest {
  const StudentLeaveRequest({
    required this.type,
    required this.startDateTime,
    required this.endDateTime,
    required this.reason,
    this.attachment,
    this.leaveClass = '1',
  });

  final String leaveClass;
  final StudentLeaveType type;
  final DateTime startDateTime;
  final DateTime endDateTime;
  final String reason;
  final StudentLeaveAttachment? attachment;
}

class StudentLeaveAttachment {
  const StudentLeaveAttachment({
    required this.fileName,
    this.filePath,
    this.bytes,
  });

  final String fileName;
  final String? filePath;
  final Uint8List? bytes;

  bool get hasData {
    final bool hasFilePath = filePath?.trim().isNotEmpty ?? false;
    return hasFilePath || bytes != null;
  }
}

final RegExp _failed = RegExp('不成功|未成功|未存檔|失敗|錯誤|未完成|異常');
final RegExp _submitted = RegExp(
  r'^(?:(?:請?假單|資料)(?:新增成功|已新增|送出成功|存檔成功)|新增成功)[!！。]?$',
);
final RegExp _deleted = RegExp(r'^(?:請?假單|資料)?刪除(?:成功|完成)[!！。]?$');
final RegExp _alert = RegExp(r'''alert\s*\(\s*(["'])(.*?)\1\s*\)''');

// SIS may return plain status lines or JavaScript alerts. Generic words
// such as 成功 can also describe unrelated steps like uploading a file.
bool? _operationResult(String text, RegExp success) {
  if (_failed.hasMatch(text)) return false;
  final messages = <String>[
    ...const LineSplitter().convert(text),
    for (final match in _alert.allMatches(text)) match[2]!,
  ];
  return messages.any((message) => success.hasMatch(message.trim()))
      ? true
      : null;
}

class StudentLeaveSubmitResult {
  const StudentLeaveSubmitResult({
    required this.statusCode,
    required this.body,
    required this.confirmation,
  });

  final int? statusCode;
  final String body;
  final StudentLeaveConfirmation confirmation;

  bool? get looksSuccessful {
    final String statusText = _submitResultStatusText(confirmation, body);
    return _operationResult(statusText, _submitted);
  }
}

String _submitResultStatusText(
  StudentLeaveConfirmation confirmation,
  String body,
) {
  // messages is a filtered, six-line display summary. Read the complete
  // response so a later error or a status omitted from that summary survives.
  // Script-only SIS responses have no parsed text, so retain the body fallback.
  final String text = confirmation.rawText.trim().isEmpty
      ? body
      : confirmation.rawText;
  final RegExp instruction = RegExp(r'^(?:\(\d+\)|請同學)|注意以下說明');
  return <String>[text, ...confirmation.messages]
      .expand(const LineSplitter().convert)
      .map((String line) => line.trim())
      .where((String line) => line.isNotEmpty && !instruction.hasMatch(line))
      .join('\n');
}

class StudentLeaveDeleteResult {
  const StudentLeaveDeleteResult({
    required this.statusCode,
    required this.body,
  });

  final int? statusCode;
  final String body;

  bool? get looksSuccessful {
    // SIS may finish the deletion before returning HTTP 503. The caller must
    // refresh the records to determine the outcome instead of retrying it.
    if (statusCode == 503) return null;
    return _operationResult(body, _deleted);
  }
}

class StudentLeavePreviewResult {
  const StudentLeavePreviewResult({
    required this.statusCode,
    required this.body,
    required this.confirmation,
    required this.confirmForm,
  });

  final int? statusCode;
  final String body;
  final StudentLeaveConfirmation confirmation;
  final StudentLeaveConfirmForm confirmForm;
}

class StudentLeaveConfirmForm {
  const StudentLeaveConfirmForm({required this.action, required this.fields});

  final String action;
  final Map<String, String> fields;
}

class StudentLeaveConfirmation {
  const StudentLeaveConfirmation({
    required this.sections,
    required this.messages,
    required this.rawText,
    this.noticeLines = const <String>[],
  });

  final List<StudentLeaveConfirmationSection> sections;
  final List<String> messages;
  final String rawText;
  final List<String> noticeLines;

  bool get hasStructuredData =>
      sections.any(
        (StudentLeaveConfirmationSection section) => section.fields.isNotEmpty,
      ) ||
      messages.isNotEmpty;
}

class StudentLeaveConfirmationSection {
  const StudentLeaveConfirmationSection({
    required this.title,
    required this.fields,
  });

  final String title;
  final List<StudentLeaveConfirmationField> fields;
}

class StudentLeaveConfirmationField {
  const StudentLeaveConfirmationField({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;
}
