@TestOn('vm')
library;

import 'dart:io';

import 'package:nsysu_crawler/nsysu_crawler.dart';
import 'package:nsysu_crawler/src/parsers/html_parser.dart';
import 'package:test/test.dart';

String _fixture(String name) =>
    File('test/fixtures/student_leave_$name.html').readAsStringSync();

void main() {
  group('parseStudentLeaveRecords', () {
    final recordsHtml = _fixture('records');

    test('a truncated row invalidates the entire records page', () {
      final truncated = recordsHtml.replaceFirst('<td></td>', '');
      expect(tryParseStudentLeaveRecords(truncated), isNull);
    });

    test('an explicit empty semester may use a single spanning cell', () {
      final empty = recordsHtml.replaceFirst(
        RegExp(r'<tr>\s*<td>.*</tr>', dotAll: true),
        '<tr><td colspan="10">無請假紀錄</td></tr>',
      );
      expect(tryParseStudentLeaveRecords(empty), isEmpty);
    });

    test('layout tables do not duplicate records or shift columns', () {
      final records = parseStudentLeaveRecords(
        '<table><tr><td>$recordsHtml</td></tr></table>',
      );
      expect(records.map((StudentLeaveRecord r) => r.number), <String>[
        'SL1130001',
        'SL1130002',
      ]);
    });

    test('only an enabled delete action for this record permits deletion', () {
      final action = RegExp('<a href="SLAMS_stuLeave_ischecked[^<]+</a>');
      for (final String replacement in <String>[
        '不可刪除',
        '<button disabled>刪除</button>',
        '<a href="#">不可刪除</a>',
        '<a href="SLAMS_stuLeave_ischecked.php?SLA_SNO=OTHER&amp;act=check">刪除</a>',
      ]) {
        expect(
          parseStudentLeaveRecords(
            recordsHtml.replaceFirst(action, replacement),
          ).first.canDelete,
          isFalse,
          reason: replacement,
        );
      }
      expect(
        parseStudentLeaveRecords(
          recordsHtml.replaceFirst(
            action,
            """<a href="javascript:isTcheck('SL1130001')">刪除</a>""",
          ),
        ).first.canDelete,
        isTrue,
      );
    });

    test('parses leave records and related links from HTML', () {
      final result = parseStudentLeaveRecords(recordsHtml);

      expect(result.length, 2);
      expect(result[0].number, 'SL1130001');
      expect(result[0].schoolYear, '113');
      expect(result[0].semester, '1');
      expect(result[0].category, '病假');
      expect(result[0].dateRange, '2025-01-06 09:00 ~ 2025-01-06 12:00');
      expect(result[0].tutorStatus, '已通過');
      expect(result[0].chairStatus, '審核中');
      expect(result[0].instructorStatus, '免審核');
      expect(result[0].proofText, '病假證明.pdf');
      expect(
        result[0].proofUrl,
        'https://sis.nsysu.edu.tw/SLAMS/download.php?id=SL1130001',
      );
      expect(
        result[0].printUrl,
        'https://sis.nsysu.edu.tw/SLAMS/SLAMS_stuLeave_print.php?id=SL1130001',
      );
      expect(result[0].canDelete, isTrue);
      expect(result[1].number, 'SL1130002');
      expect(result[1].proofText, '無');
      expect(result[1].canDelete, isFalse);
      expect(result[1].proofUrl, isNull);
      expect(result[1].printUrl, isNull);
    });

    test('rejects untrusted proof and print links', () {
      const List<String> untrustedLinks = <String>[
        'https://evil.example/collect',
        '//evil.example/collect',
        'http://sis.nsysu.edu.tw/SLAMS/download.php?id=1',
        'javascript:alert(1)',
        'https://sis.nsysu.edu.tw:444/SLAMS/download.php?id=1',
      ];

      for (final String href in untrustedLinks) {
        final proofResult = parseStudentLeaveRecords(
          recordsHtml.replaceFirst('download.php?id=SL1130001', href),
        );
        expect(proofResult.first.proofUrl, isNull, reason: href);

        final printResult = parseStudentLeaveRecords(
          recordsHtml.replaceFirst(
            'SLAMS_stuLeave_print.php?id=SL1130001',
            href,
          ),
        );
        expect(printResult.first.printUrl, isNull, reason: href);
      }
    });

    test('allows SIS proof storage paths but not arbitrary SIS pages', () {
      final storedProof = parseStudentLeaveRecords(
        recordsHtml.replaceFirst(
          'download.php?id=SL1130001',
          '/doctr02/2026/proof.pdf',
        ),
      );
      expect(
        storedProof.first.proofUrl,
        'https://sis.nsysu.edu.tw/doctr02/2026/proof.pdf',
      );

      final arbitraryPage = parseStudentLeaveRecords(
        recordsHtml.replaceFirst(
          'download.php?id=SL1130001',
          '/SLAMS/other.php',
        ),
      );
      expect(arbitraryPage.first.proofUrl, isNull);
    });
  });

  group('parseStudentLeaveFormConstraints', () {
    final addHtml = _fixture('add_form');

    test('HTML maxlength overrides a visible character hint', () {
      final hint = parseStudentLeaveFormConstraints(addHtml)!;
      final attribute = parseStudentLeaveFormConstraints(
        addHtml.replaceFirst('<textarea', '<textarea maxlength="8"'),
      )!;
      expect(hint.reasonLength('👨‍👩‍👦'), 1);
      expect(attribute.maxReasonLength, 8);
      expect(attribute.reasonLength('👨‍👩‍👦'), 8);
    });

    test('rejects disabled and foreign controls in the add form', () {
      for (final String attribute in ['disabled', 'form="other"']) {
        expect(
          parseStudentLeaveFormConstraints(
            addHtml.replaceFirst(
              '<select name="class_name"',
              '<select $attribute name="class_name"',
            ),
          ),
          isNull,
        );
      }
      expect(
        parseStudentLeaveFormConstraints(
          addHtml
              .replaceFirst('<select', '<fieldset disabled><select')
              .replaceFirst('</select>', '</select></fieldset>'),
        ),
        isNull,
      );
    });

    test('skips disabled groups for leave types and time slots', () {
      final html = addHtml.replaceAllMapped(
        RegExp('<option value="(11|09:30)">[^<]+</option>'),
        (Match match) => '<optgroup disabled>${match[0]}</optgroup>',
      );
      final constraints = parseStudentLeaveFormConstraints(html)!;
      expect(
        constraints.leaveTypes.map((StudentLeaveType t) => t.code),
        <String>['12', '20'],
      );
      expect(constraints.startTimes, <String>['09:00', '10:00']);
      expect(constraints.endTimes, <String>['09:00', '10:00']);
    });

    test('parses the SIS form options and conservative upload limit', () {
      final result = parseStudentLeaveFormConstraints(addHtml);

      expect(result, isNotNull);
      expect(
        result!.leaveTypes.map((StudentLeaveType type) => type.code),
        <String>['11', '12', '20'],
      );
      expect(
        result.leaveTypes.map((StudentLeaveType type) => type.name),
        <String>['公假', '事假', '心理不適'],
      );
      expect(result.firstStartDate, DateTime(2026, 2));
      expect(result.lastStartDate, DateTime(2026, 9));
      expect(result.firstEndDate, DateTime(2026, 2));
      expect(result.lastEndDate, DateTime(2026, 9));
      expect(result.startTimes, <String>['09:00', '09:30', '10:00']);
      expect(result.endTimes, <String>['09:00', '09:30', '10:00']);
      expect(result.maxReasonLength, 100);
      expect(result.allowedAttachmentExtensions, <String>['pdf']);
      expect(result.maxAttachmentBytes, 1572864);
    });

    test(
      'allows September 10 leave when initial end minimum is September 13',
      () {
        final html = addHtml
            .replaceAll('2026-02-01', '2026-09-01')
            .replaceAll('2026-07-12', '2026-09-13')
            .replaceAll('max="2026-09-01"', 'max="2027-02-01"');
        final constraints = parseStudentLeaveFormConstraints(html)!;

        StudentLeaveRequest request(DateTime start, DateTime end) =>
            StudentLeaveRequest(
              type: constraints.leaveTypes.first,
              startDateTime: start,
              endDateTime: end,
              reason: '補請假',
            );

        expect(constraints.firstEndDate, DateTime(2026, 9));
        expect(
          constraints.validate(
            request(DateTime(2026, 9, 10, 9), DateTime(2026, 9, 10, 10)),
          ),
          isNull,
        );
        for (final StudentLeaveRequest invalid in <StudentLeaveRequest>[
          request(DateTime(2026, 8, 31, 9), DateTime(2026, 8, 31, 10)),
          request(DateTime(2027, 2, 2, 9), DateTime(2027, 2, 2, 10)),
          request(DateTime(2026, 9, 10, 10), DateTime(2026, 9, 10, 9)),
          request(DateTime(2026, 9, 10, 9), DateTime(2026, 9, 10, 9)),
        ]) {
          expect(
            constraints.validate(invalid),
            StudentLeaveRequestIssue.invalidDateRange,
          );
        }
      },
    );

    test(
      'returns null rather than guessing when required limits are absent',
      () {
        const String html = '''
      <form action="SLAMS_stuLeave_add_view.php">
        <select name="class_name"><option value="12">事假</option></select>
      </form>
      ''';

        expect(parseStudentLeaveFormConstraints(html), isNull);
      },
    );

    test('recovers unique controls reparented by malformed SIS markup', () {
      const String html = '''
      <form action="SLAMS_stuLeave_add_view.php"></form>
      <select name="class_name"><option value="12">事假</option></select>
      <input name="start_date" min="2026-02-01">
      <input name="end_date" max="2026-09-01">
      <select name="start_time"><option value="09:00">09:00</option></select>
      <select name="end_time"><option value="09:30">09:30</option></select>
      <textarea name="sla_cont" maxlength="100"></textarea>
      <p>僅限 PDF，2 MB</p>
      <input name="upload_file">
      <script>const maxSize = 1.5 * 1024 * 1024;</script>
      ''';

      final result = parseStudentLeaveFormConstraints(html);

      expect(result, isNotNull);
      expect(result!.leaveTypes.single.code, '12');
      expect(result.startTimes, <String>['09:00']);
      expect(result.endTimes, <String>['09:30']);
      expect(result.maxAttachmentBytes, 1572864);

      for (final String prefix in ['<select form="other"', '<form><select']) {
        final foreign = html.replaceFirst('<select', prefix);
        expect(parseStudentLeaveFormConstraints(foreign), isNull);
      }
      final ambiguousHtml = html.replaceFirst(
        '<select name="class_name"><option value="12">事假</option></select>',
        '<select name="class_name"><option value="12">事假</option></select>\n'
            '<select name="class_name"><option value="13">病假</option></select>',
      );
      expect(parseStudentLeaveFormConstraints(ambiguousHtml), isNull);
    });

    test('rejects untrusted or ambiguous form structure', () {
      expect(
        parseStudentLeaveFormConstraints(
          addHtml.replaceFirst(
            'action="SLAMS_stuLeave_add_view.php"',
            'action="https://evil.example/SLAMS/SLAMS_stuLeave_add_view.php"',
          ),
        ),
        isNull,
      );
      expect(parseStudentLeaveFormConstraints('$addHtml$addHtml'), isNull);
      expect(
        parseStudentLeaveFormConstraints(
          addHtml.replaceFirst(
            '<select name="class_name">',
            '<select name="class_name"><option value="13">病假</option>\n'
                '</select><select name="class_name">',
          ),
        ),
        isNull,
      );
    });

    test('rejects out-of-range time values instead of normalizing them', () {
      final html = addHtml
          .replaceAll('value="09:00"', 'value="24:00"')
          .replaceAll('value="09:30"', 'value="99:99"')
          .replaceAll('value="10:00"', 'value="12:60"');

      expect(parseStudentLeaveFormConstraints(html), isNull);
    });

    test('fails closed when the server advertises unsupported file types', () {
      final html = addHtml.replaceFirst(
        '<input type="file" name="upload_file">',
        '<input type="file" name="upload_file" accept=".pdf,.jpg">',
      );

      expect(parseStudentLeaveFormConstraints(html), isNull);
    });

    test('caps a server-advertised upload limit at the client hard limit', () {
      final html = addHtml.replaceFirst(
        '1.5 * 1024 * 1024',
        '100 * 1024 * 1024',
      );

      final result = parseStudentLeaveFormConstraints(html);

      expect(result, isNotNull);
      expect(result!.maxAttachmentBytes, 10 * 1024 * 1024);
    });
  });

  group('parseStudentLeaveConfirmForm', () {
    final confirmHtml = _fixture('confirm_form');

    test('keeps wrapped notices separate from compact result messages', () {
      const String html =
          '<table><tr><td><font>請同學注意以下說明：</font>'
          '<br>(1)如有錯誤請修改。<div>(2)請確認內容。</div>'
          '</td></tr></table><p>假單新增成功</p>';
      final confirmation = parseStudentLeaveConfirmation(html);
      expect(confirmation.noticeLines, <String>[
        '請同學注意以下說明：',
        '(1)如有錯誤請修改。',
        '(2)請確認內容。',
      ]);
      expect(
        StudentLeaveSubmitResult(
          statusCode: 200,
          body: html,
          confirmation: confirmation,
        ).looksSuccessful,
        isTrue,
      );
    });

    test('parses preview confirmation form fields from HTML', () {
      final result = parseStudentLeaveConfirmForm(confirmHtml);

      expect(result, isNotNull);
      expect(result!.action, 'SLAMS_stuLeave_add_act.php');
      expect(result.fields['Lclass'], 'stu');
      expect(result.fields['sub_Lclass'], 'student');
      expect(result.fields['s_date'], '2025-01-06');
      expect(result.fields['s_time'], '09:00');
      expect(result.fields['e_date'], '2025-01-06');
      expect(result.fields['e_time'], '12:00');
      expect(result.fields['sla_cont'], '身體不適');
      expect(result.fields['class_name'], '02');

      final confirmation = parseStudentLeaveConfirmation(confirmHtml);
      expect(confirmation.noticeLines, hasLength(5));
      expect(confirmation.noticeLines[0], '請同學注意以下說明：');
      expect(confirmation.noticeLines[1], startsWith('(1)不需課程請假期間：'));
      expect(confirmation.noticeLines[2], contains('請同學檢查請假單內容是否正確'));
      expect(confirmation.noticeLines[3], contains('系所主任代替導師'));
      expect(confirmation.noticeLines[4], contains('自動mail通知'));
    });

    test('falls back to broad notice search when structure is unknown', () {
      const String html = '''
      <html>
        <body>
          <section>
            請同學注意以下說明：<br>
            (1)不需課程請假期間：YYYY/MM/DD至YYYY/MM/DD。<br>
            (2)請同學檢查請假單內容是否正確。
          </section>
        </body>
      </html>
      ''';

      final confirmation = parseStudentLeaveConfirmation(html);

      expect(confirmation.noticeLines, hasLength(3));
      expect(confirmation.noticeLines[0], '請同學注意以下說明：');
      expect(confirmation.noticeLines[1], startsWith('(1)不需課程請假期間：'));
      expect(confirmation.noticeLines[2], contains('檢查請假單內容是否正確'));
    });

    test('keeps checked radio and checkbox values only', () {
      final html = confirmHtml.replaceFirst('</form>', '''
            <input type="radio" name="confirm" value="N" />
            <input type="radio" name="confirm" value="Y" checked />
            <input type="checkbox" name="notify" value="N" />
            <input type="radio" name="defaultRadio" checked />
            <input type="checkbox" name="defaultCheck" checked />
            <input type="checkbox" name="explicitEmpty" checked value="" />
            <input type="checkbox" name="courseFlag" value="selected" checked />
            <input type="checkbox" name="courseFlag" value="unselected" />
</form>''');

      final result = parseStudentLeaveConfirmForm(html);

      expect(result, isNotNull);
      expect(result!.fields['confirm'], 'Y');
      expect(result.fields['notify'], isNull);
      expect(result.fields['defaultRadio'], 'on');
      expect(result.fields['defaultCheck'], 'on');
      expect(result.fields['explicitEmpty'], '');
      expect(result.fields['courseFlag'], 'selected');
    });

    test(
      'retains blank confirmation cells before pairing labels and values',
      () {
        const String html = '''
      <html>
        <body>
          <table>
            <tr><td>假單資料</td></tr>
            <tr>
              <td>請假事由</td>
              <td></td>
              <td>備註</td>
              <td>Doctor visit (follow-up)</td>
            </tr>
          </table>
          <table>
            <tr><td>請假期間課程名稱</td></tr>
            <tr>
              <th>日期</th><th>節次</th><th>任課教師</th><th>課目名稱</th>
            </tr>
            <tr>
              <td>2026-08-11</td><td></td><td>王老師</td><td>資料結構</td>
            </tr>
          </table>
        </body>
      </html>
      ''';

        final confirmation = parseStudentLeaveConfirmation(html);
        final fields = confirmation.sections
            .expand((StudentLeaveConfirmationSection section) => section.fields)
            .toList();

        expect(fields[0].label, '請假事由');
        expect(fields[0].value, '空');
        expect(fields[1].label, '備註');
        expect(fields[1].value, 'Doctor visit (follow-up)');
        String valueFor(String label) =>
            fields.singleWhere((field) => field.label == label).value;
        expect(valueFor('節次'), '空');
        expect(valueFor('課目名稱'), '資料結構');
      },
    );

    test('each nested course row retains repeated and blank cells', () {
      const html = '''
        <table><tr><td><table>
          <tr><td>請假期間課程名稱</td></tr>
          <tr><th>日期</th><th>節次</th><th>任課教師</th><th>課目名稱</th></tr>
          <tr><td>08-11</td><td>1</td><td>王老師</td><td>資料結構</td></tr>
          <tr><td>08-11</td><td></td><td>王老師</td><td>演算法</td></tr>
          <tr><td>08-12</td><td>1</td><td>王老師</td><td>資料結構</td></tr>
        </table></td></tr></table>
      ''';
      final sections = parseStudentLeaveConfirmation(html).sections;
      expect(
        sections.map((section) => section.fields.map((field) => field.value)),
        [
          ['08-11', '1', '王老師', '資料結構'],
          ['08-11', '空', '王老師', '演算法'],
          ['08-12', '1', '王老師', '資料結構'],
        ],
      );
    });

    test('long notices do not crowd out preview warnings', () {
      final notices = List.generate(8, (i) => '($i)請確認資料<br>').join();
      final confirmation = parseStudentLeaveConfirmation(
        '<p>請同學注意以下說明：</p>$notices<p>假單時間有錯誤</p>',
      );
      expect(confirmation.messages, contains('假單時間有錯誤'));
    });

    test('rejects untrusted or ambiguous confirmation forms', () {
      const field = '<input type="hidden" name="Lclass" value="stu" />';
      StudentLeaveConfirmForm? withControls(String controls) =>
          parseStudentLeaveConfirmForm(
            confirmHtml.replaceFirst(field, '$field\n$controls'),
          );

      final external = confirmHtml.replaceFirst(
        'action="SLAMS_stuLeave_add_act.php"',
        'action="https://evil.example/collect"',
      );
      expect(parseStudentLeaveConfirmForm(external), isNull);
      expect(parseStudentLeaveConfirmForm('$confirmHtml$confirmHtml'), isNull);
      expect(
        withControls('<input type="hidden" name="Lclass" value="duplicate" />'),
        isNull,
      );
      final disabledDuplicate = withControls(
        '<input type="hidden" name="Lclass" value="ignored" disabled />',
      );
      expect(disabledDuplicate?.fields['Lclass'], 'stu');

      final effectivelyDisabled = withControls('''
<fieldset disabled>
  <input name="Lclass" value="fieldset-ignored" />
</fieldset>
<input name="otherOwner" value="ignored" form="different-form" />
<select name="disabledChoice">
  <optgroup disabled>
    <option selected value="ignored">ignored</option>
  </optgroup>
</select>
''');
      expect(effectivelyDisabled, isNotNull);
      expect(effectivelyDisabled!.fields['Lclass'], 'stu');
      expect(effectivelyDisabled.fields['otherOwner'], isNull);
      expect(effectivelyDisabled.fields['disabledChoice'], isNull);
    });
  });
}
