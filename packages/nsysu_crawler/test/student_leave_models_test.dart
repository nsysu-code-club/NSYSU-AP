import 'dart:typed_data';

import 'package:nsysu_crawler/nsysu_crawler.dart';
import 'package:nsysu_crawler/src/parsers/html_parser.dart';
import 'package:test/test.dart';

void main() {
  group('StudentLeaveSemester', () {
    test('calculates the current academic semester', () {
      final cases = {
        DateTime(2026, 7, 14): '1142',
        DateTime(2026, 8): '1151',
        DateTime(2026, 12, 31): '1151',
        DateTime(2027): '1151',
        DateTime(2027, 1, 31): '1151',
        DateTime(2027, 2): '1152',
        DateTime(2027, 7, 31): '1152',
      };
      for (final entry in cases.entries) {
        expect(
          StudentLeaveSemester.current(now: entry.key).code,
          entry.value,
          reason: entry.key.toString(),
        );
      }
    });

    test('builds recent semesters in descending order', () {
      final List<StudentLeaveSemester> semesters = StudentLeaveSemester.recent(
        count: 4,
        now: DateTime(2026, 7, 14),
      );
      expect(
        semesters.map((StudentLeaveSemester value) => value.code),
        <String>['1142', '1141', '1132', '1131'],
      );
    });
  });

  group('StudentLeaveReviewStatus', () {
    test('keeps negative and exempt statuses out of approved', () {
      const Map<String, StudentLeaveReviewStatus> cases =
          <String, StudentLeaveReviewStatus>{
            '已通過': StudentLeaveReviewStatus.approved,
            '未確認': StudentLeaveReviewStatus.pending,
            'not confirmed': StudentLeaveReviewStatus.pending,
            'not-confirmed': StudentLeaveReviewStatus.pending,
            '審核中': StudentLeaveReviewStatus.pending,
            '未通過': StudentLeaveReviewStatus.rejected,
            '退件待補': StudentLeaveReviewStatus.rejected,
            '未完成': StudentLeaveReviewStatus.rejected,
            'not approved': StudentLeaveReviewStatus.rejected,
            'unapproved': StudentLeaveReviewStatus.rejected,
            'disapproved': StudentLeaveReviewStatus.rejected,
            'not completed': StudentLeaveReviewStatus.rejected,
            '未審核': StudentLeaveReviewStatus.pending,
            '不須確認': StudentLeaveReviewStatus.noReview,
            '免確認': StudentLeaveReviewStatus.noReview,
            'unexpected status': StudentLeaveReviewStatus.unknown,
          };

      for (final MapEntry<String, StudentLeaveReviewStatus> entry
          in cases.entries) {
        expect(
          resolveStudentLeaveReviewStatus(entry.key),
          entry.value,
          reason: entry.key,
        );
      }
    });

    test('unknown and rejected records are not summarized as approved', () {
      StudentLeaveReviewStatus overall(
        String tutor,
        String chair,
        String instructor,
      ) => resolveStudentLeaveOverallStatus(
        StudentLeaveRecord(
          number: 'SL1',
          schoolYear: '115',
          semester: '1',
          category: '事假',
          dateRange: '',
          tutorStatus: tutor,
          chairStatus: chair,
          instructorStatus: instructor,
          proofText: '無',
        ),
      );
      expect(
        overall('已通過', '免審核', 'new server status'),
        StudentLeaveReviewStatus.unknown,
      );
      expect(overall('審核中', '未通過', '已通過'), StudentLeaveReviewStatus.rejected);
    });
  });

  group('StudentLeaveFormConstraints', () {
    final StudentLeaveFormConstraints constraints = StudentLeaveFormConstraints(
      leaveTypes: const <StudentLeaveType>[
        StudentLeaveType(code: '12', name: '事假'),
      ],
      firstStartDate: DateTime(2026, 2),
      lastStartDate: DateTime(2026, 9, 30),
      firstEndDate: DateTime(2026, 7),
      lastEndDate: DateTime(2026, 9, 30),
      startTimes: const <String>['09:00', '09:30'],
      endTimes: const <String>['09:30', '10:00'],
      maxReasonLength: 5,
      allowedAttachmentExtensions: const <String>['pdf'],
      maxAttachmentBytes: 10,
    );

    test(
      'end options respect the first allowed day and roll over at closing',
      () {
        final DateTime july = DateTime(2026, 7);
        expect(
          constraints.nextEnd(DateTime(2026, 6, 30, 9)),
          DateTime(2026, 7, 1, 9, 30),
        );
        final DateTime closing = DateTime(2026, 7, 1, 10);
        expect(constraints.endsOn(july, closing), isEmpty);
        expect(constraints.nextEnd(closing), DateTime(2026, 7, 2, 9, 30));
        expect(constraints.startsOn(DateTime(2026, 10)), isEmpty);
      },
    );

    test('accepts a request that matches the live form constraints', () {
      expect(constraints.validate(_leaveRequest()), isNull);
      expect(constraints.allowsAttachmentFileName('PROOF.PDF'), isTrue);
    });

    test('rejects date ranges or times with no possible end', () {
      final DateTime september = DateTime(2026, 9);
      StudentLeaveFormConstraints build({
        int lastDay = 1,
        String start = '09:00',
        String end = '10:00',
      }) => StudentLeaveFormConstraints(
        leaveTypes: constraints.leaveTypes,
        firstStartDate: september,
        lastStartDate: DateTime(2026, 9, lastDay),
        firstEndDate: september,
        lastEndDate: september,
        startTimes: <String>[start],
        endTimes: <String>[end],
        maxReasonLength: constraints.maxReasonLength,
        allowedAttachmentExtensions: constraints.allowedAttachmentExtensions,
        maxAttachmentBytes: constraints.maxAttachmentBytes,
      );
      expect(() => build(lastDay: 2), throwsArgumentError);
      expect(() => build(start: '10:00', end: '09:00'), throwsArgumentError);
    });

    test('rejects caller-controlled leave classes', () {
      expect(
        constraints.validate(_leaveRequest(leaveClass: 'admin')),
        StudentLeaveRequestIssue.invalidLeaveClass,
      );
    });

    test('rejects unsupported dates, times and long reasons', () {
      expect(
        constraints.validate(_leaveRequest(start: DateTime(2026, 1, 31, 9))),
        StudentLeaveRequestIssue.invalidDateRange,
      );
      expect(
        constraints.validate(_leaveRequest(end: DateTime(2026, 6, 30, 9, 30))),
        StudentLeaveRequestIssue.invalidDateRange,
      );
      expect(
        constraints.validate(_leaveRequest(start: DateTime(2026, 7, 1, 9, 15))),
        StudentLeaveRequestIssue.invalidTime,
      );
      expect(
        constraints.validate(_leaveRequest(reason: '超過五個字限制')),
        StudentLeaveRequestIssue.reasonTooLong,
      );
    });

    test('compares timestamps at submitted minute precision', () {
      expect(
        constraints.validate(
          _leaveRequest(
            start: DateTime(2026, 7, 1, 9, 30, 10),
            end: DateTime(2026, 7, 1, 9, 30, 50),
          ),
        ),
        StudentLeaveRequestIssue.invalidDateRange,
      );
    });

    test('enforces UTF-16 maxlength at the boundary', () {
      expect(constraints.validate(_leaveRequest(reason: '事假日😀')), isNull);
      expect(
        constraints.validate(_leaveRequest(reason: '事假日😀a')),
        StudentLeaveRequestIssue.reasonTooLong,
      );
    });

    test('rejects invalid, empty and oversized attachments', () {
      StudentLeaveRequestIssue? validate(String name, int size) =>
          constraints.validate(
            _leaveRequest(
              attachment: StudentLeaveAttachment(
                fileName: name,
                bytes: Uint8List(size),
              ),
            ),
          );
      expect(
        validate('proof.jpg', 1),
        StudentLeaveRequestIssue.invalidAttachment,
      );
      expect(
        validate('proof.pdf', 0),
        StudentLeaveRequestIssue.emptyAttachment,
      );
      expect(
        validate('proof.pdf', 11),
        StudentLeaveRequestIssue.attachmentTooLarge,
      );
    });
  });

  group('StudentLeaveSubmitResult', () {
    const StudentLeaveConfirmation confirmation = StudentLeaveConfirmation(
      sections: <StudentLeaveConfirmationSection>[],
      messages: <String>[],
      rawText: '',
    );

    bool? success(
      String body, [
      StudentLeaveConfirmation parsed = confirmation,
    ]) => StudentLeaveSubmitResult(
      statusCode: 200,
      body: body,
      confirmation: parsed,
    ).looksSuccessful;

    test('only explicit operation results establish success', () {
      expect(success('請先存檔'), isNull);
      expect(success('附件上傳成功'), isNull);
      bool? deleted(String body) =>
          StudentLeaveDeleteResult(statusCode: 200, body: body).looksSuccessful;
      expect(deleted('刪除未成功'), isFalse);
      expect(deleted('查詢成功，是否刪除？'), isNull);
      expect(deleted("<script>alert('假單刪除成功!')</script>"), isTrue);
    });

    test('detects successful submit responses', () {
      expect(success('假單新增成功'), isTrue);
    });

    test('ignores instructional notice text when result message succeeds', () {
      const messages = <String>[
        '請同學注意以下說明：',
        '(3)於系所導生名冊未完成安排前，系統將以系所主任代替導師。',
        '假單新增成功',
      ];
      const parsed = StudentLeaveConfirmation(
        sections: <StudentLeaveConfirmationSection>[],
        messages: messages,
        rawText: '',
      );
      expect(success('\n${messages.join('\n')}\n', parsed), isTrue);
    });

    test('does not treat negative success words as successful', () {
      const List<String> bodies = <String>[
        '假單未存檔',
        '假單新增未成功',
        '假單新增成功\n假單未存檔',
        '儲存不成功',
        '交易未完成',
        '假單送出失敗',
        '系統錯誤',
        '處理異常',
      ];

      for (final String body in bodies) {
        expect(success(body), isFalse);
      }
    });

    test('uses statuses omitted from the display summary', () {
      const Map<String, bool> statuses = <String, bool>{
        '處理異常': false,
        '資料已新增': true,
      };
      for (final MapEntry<String, bool> status in statuses.entries) {
        final String body = '<html><body>假單送出結果\n${status.key}</body></html>';
        final StudentLeaveConfirmation parsed = parseStudentLeaveConfirmation(
          body,
        );
        expect(parsed.messages, <String>['假單送出結果']);
        expect(success(body, parsed), status.value);
      }
    });

    test('detects a failure beyond the six-line display summary', () {
      final String body =
          '<html><body>'
          '${List<String>.generate(6, (int i) => '假單處理步驟 $i 完成').join('\n')}'
          '\n假單送出失敗</body></html>';
      final StudentLeaveConfirmation parsed = parseStudentLeaveConfirmation(
        body,
      );
      expect(parsed.messages, hasLength(6));
      expect(parsed.messages, isNot(contains('假單送出失敗')));
      expect(success(body, parsed), isFalse);
    });

    test('retains script-only SIS success responses', () {
      const String body =
          "<script>alert('請假單新增成功')</script>"
          "<script>window.location.href='SLAMS_sendmail.php'</script>";
      final StudentLeaveConfirmation parsed = parseStudentLeaveConfirmation(
        body,
      );
      expect(parsed.rawText, isEmpty);
      expect(success(body, parsed), isTrue);
    });

    test('does not reintroduce notices when no result is available', () {
      const String body = '''
<html><body>
請同學注意以下說明：
(3)於系所導生名冊未完成安排前，系統將以系所主任代替導師。
</body></html>''';
      expect(success(body, parseStudentLeaveConfirmation(body)), isNull);
    });

    test('treats unrecognized submit responses as unknown', () {
      expect(success('系統已收到資料，請稍後查詢處理狀態'), isNull);
    });
  });
}

StudentLeaveRequest _leaveRequest({
  DateTime? start,
  DateTime? end,
  String reason = '事假',
  StudentLeaveAttachment? attachment,
  String leaveClass = '1',
}) {
  return StudentLeaveRequest(
    leaveClass: leaveClass,
    type: const StudentLeaveType(code: '12', name: '事假'),
    startDateTime: start ?? DateTime(2026, 7, 1, 9),
    endDateTime: end ?? DateTime(2026, 7, 1, 9, 30),
    reason: reason,
    attachment: attachment,
  );
}
