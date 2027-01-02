import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart';
import 'package:nsysu_crawler/src/models/student_leave.dart';
import 'package:nsysu_crawler/src/utils/student_leave.dart';

part 'student_leave_form_parser.dart';

dom.Document _sisDocument(String html) => parse(html, encoding: 'BIG-5');

typedef StudentLeavePreview = ({
  StudentLeaveConfirmForm form,
  StudentLeaveConfirmation confirmation,
});

StudentLeavePreview? parseStudentLeavePreview(String html) {
  final dom.Document document = _sisDocument(html);
  // Read controls before extracting display text, which modifies the DOM.
  final StudentLeaveConfirmForm? form = _confirmForm(document);
  if (form == null) return null;
  return (form: form, confirmation: _confirmation(document));
}

StudentLeaveConfirmation parseStudentLeaveConfirmation(String html) =>
    _confirmation(_sisDocument(html));

StudentLeaveConfirmation _confirmation(dom.Document document) {
  document
      .querySelectorAll('script, style, noscript')
      .forEach((dom.Element element) => element.remove());

  final List<StudentLeaveConfirmationSection> sections =
      <StudentLeaveConfirmationSection>[];
  final Set<String> seenFields = <String>{};

  for (final dom.Element table in document.getElementsByTagName('table')) {
    String currentTitle = _cleanText(
      table.querySelector('caption')?.text ?? '',
    );
    final List<StudentLeaveConfirmationField> fields =
        <StudentLeaveConfirmationField>[];
    List<String>? courseHeaderLabels;
    bool hasCourseRows = false;

    void addCourse(List<String> labels, List<String> values) {
      // Each course owns its cells, even when another row is identical.
      sections.add(
        StudentLeaveConfirmationSection(
          title: currentTitle,
          fields: <StudentLeaveConfirmationField>[
            for (int i = 0; i < labels.length; i++)
              StudentLeaveConfirmationField(
                label: labels[i],
                value: values[i].isEmpty ? '空' : values[i],
              ),
          ],
        ),
      );
    }

    for (final dom.Element row in _leaveRows(table)) {
      final List<String> cells = <String>[
        for (final dom.Element cell in row.children)
          if (cell.localName == 'td' || cell.localName == 'th')
            _cleanText(cell.text),
      ];
      if (cells.isEmpty || cells.every((String text) => text.isEmpty)) continue;
      if (cells.length == 1) {
        if (currentTitle.isEmpty || _isLeaveCourseSection(cells.first)) {
          currentTitle = cells.first;
        }
        continue;
      }
      if (_isLeaveCourseSection(currentTitle)) {
        if (_isLeaveCourseHeader(cells)) {
          courseHeaderLabels = cells.map(_cleanLabel).toList();
          continue;
        }
        final List<String>? labels = courseHeaderLabels;
        if (labels != null && cells.length == labels.length) {
          addCourse(labels, cells);
          hasCourseRows = true;
          continue;
        }
      }
      for (int i = 0; i + 1 < cells.length; i += 2) {
        final String label = _cleanLabel(cells[i]);
        final String value = cells[i + 1].isEmpty ? '空' : cells[i + 1];
        if (label.isNotEmpty &&
            label != value &&
            seenFields.add('$label=$value')) {
          fields.add(StudentLeaveConfirmationField(label: label, value: value));
        }
      }
    }
    if (courseHeaderLabels != null && !hasCourseRows) {
      addCourse(
        courseHeaderLabels,
        List<String>.filled(courseHeaderLabels.length, ''),
      );
    }

    if (fields.isNotEmpty) {
      sections.add(
        StudentLeaveConfirmationSection(title: currentTitle, fields: fields),
      );
    }
  }

  // Element.text concatenates adjacent blocks and drops <br>. Keep the
  // submission result separate from any preceding instructional text.
  for (final dom.Element block in document.querySelectorAll(
    'br, div, p, tr, li, section, h1, h2, h3',
  )) {
    block.nodes
      ..insert(0, dom.Text('\n'))
      ..add(dom.Text('\n'));
  }
  final List<String> lines = _extractTextLines(document.body?.text ?? '');
  final List<String> notices = _extractLeaveNoticeLines(lines);
  final List<String> messages = lines
      .where((String line) => !notices.contains(line))
      .where(RegExp('成功|完成|確認|假單|錯誤|失敗|警告|提醒').hasMatch)
      .take(6)
      .toList();
  return StudentLeaveConfirmation(
    sections: sections,
    messages: messages,
    rawText: lines.join('\n'),
    noticeLines: notices,
  );
}

List<StudentLeaveRecord> parseStudentLeaveRecords(String html) =>
    tryParseStudentLeaveRecords(html) ?? <StudentLeaveRecord>[];

final RegExp _emptyRecords = RegExp('沒有合乎查詢條件的資料|查無請假|無請假紀錄|無請假資料');

/// An unrecognized page is distinct from a valid empty semester.
List<StudentLeaveRecord>? tryParseStudentLeaveRecords(String html) {
  final dom.Document document = _sisDocument(html);
  final List<StudentLeaveRecord> records = <StudentLeaveRecord>[];
  bool foundTable = false;
  for (final dom.Element table in document.getElementsByTagName('table')) {
    final List<dom.Element> rows = _leaveRows(table);
    if (rows.isEmpty || rows.first.children.length < 10) continue;
    final String header = _cleanText(rows.first.text);
    if (!header.contains('請假單編號') ||
        !header.contains('學年') ||
        !header.contains('學期')) {
      continue;
    }
    foundTable = true;
    for (int i = 1; i < rows.length; i++) {
      final List<dom.Element> cells = rows[i].children
          .where((dom.Element cell) => cell.localName == 'td')
          .toList();
      if (cells.length == 1 &&
          _emptyRecords.hasMatch(_cleanText(cells.single.text))) {
        continue;
      }
      // A partial list could hide a submitted request and prompt a duplicate.
      if (cells.length < 10) return null;
      final String number = _cleanText(cells[0].text);
      final dom.Element proofCell = cells[8];
      final dom.Element maintenanceCell = cells[9];
      records.add(
        StudentLeaveRecord(
          number: number,
          schoolYear: _cleanText(cells[1].text),
          semester: _cleanText(cells[2].text),
          category: _cleanText(cells[3].text),
          dateRange: _cleanText(cells[4].text),
          tutorStatus: _cleanText(cells[5].text),
          chairStatus: _cleanText(cells[6].text),
          instructorStatus: _cleanText(cells[7].text),
          proofText: _cleanText(proofCell.text),
          proofUrl: _proofHref(proofCell),
          printUrl: _hrefByText(maintenanceCell, '列印'),
          canDelete: _hasLeaveDeleteAction(maintenanceCell, number),
        ),
      );
    }
  }
  if (foundTable) return records;
  final String text = _cleanText(document.body?.text ?? document.text ?? '');
  return _emptyRecords.hasMatch(text) ? records : null;
}

String _cleanLabel(String text) {
  return _cleanText(text).replaceAll(RegExp(r'[:：]\s*$'), '');
}

bool _isLeaveCourseSection(String title) {
  return title.contains('請假期間課程名稱') || title.toLowerCase().contains('course');
}

bool _isLeaveCourseHeader(List<String> cells) {
  return cells.length == 4 &&
      cells[0].contains('日期') &&
      cells[1].contains('節次') &&
      cells[2].contains('任課教師') &&
      cells[3].contains('課目名稱');
}

// The HTML parser inserts tbody around implicit rows. Ignore rows owned by
// nested tables, including records inside a layout table.
List<dom.Element> _leaveRows(dom.Element table) => table
    .getElementsByTagName('tr')
    .where((dom.Element row) => row.parent?.parent == table)
    .toList();

bool _hasLeaveDeleteAction(dom.Element cell, String number) {
  if (number.isEmpty) return false;
  for (final dom.Element action in cell.querySelectorAll('a, button, input')) {
    if (action.attributes.containsKey('disabled') ||
        action.attributes['aria-disabled'] == 'true') {
      continue;
    }
    final String label = action.localName == 'input'
        ? action.attributes['value'] ?? ''
        : action.text;
    if (_cleanText(label) != '刪除') continue;
    final String href = action.attributes['href'] ?? '';
    final String handler = action.attributes['onclick'] ?? href;
    final RegExpMatch? check = RegExp(
      r'''^(?:javascript:\s*)?(?:return\s+)?isTcheck\(\s*['"]?([A-Za-z0-9_-]+)['"]?\s*[,)]''',
    ).firstMatch(handler.trim());
    if (check != null) return check[1] == number;
    final Uri? url = sisUri(
      href,
      allows: (String path) => path == '/SLAMS/SLAMS_stuLeave_ischecked.php',
    );
    if (url == null) continue;
    final Map<String, String> params = url.queryParameters;
    if (params['act'] == 'check' && params['SLA_SNO'] == number) return true;
  }
  return false;
}

String _cleanText(String text) {
  return text.replaceAll('\u00a0', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

List<String> _extractTextLines(String text) {
  return text
      .split(RegExp(r'[\r\n]+'))
      .map(_cleanText)
      .where((String line) => line.isNotEmpty)
      .toSet()
      .toList();
}

List<String> _extractLeaveNoticeLines(List<String> lines) {
  final int startIndex = lines.indexWhere(
    (String line) => line.contains('請同學注意以下說明'),
  );
  if (startIndex == -1) return const <String>[];

  final List<String> noticeLines = <String>[lines[startIndex]];
  for (final String line in lines.skip(startIndex + 1)) {
    if (!RegExp(r'^\(\d+\)').hasMatch(line)) break;
    noticeLines.add(line);
  }
  return noticeLines;
}

String? _proofHref(dom.Element element) {
  final String text = _cleanText(element.text);
  if (text == '無' || text.isEmpty) return null;
  return proofUri(element.querySelector('a')?.attributes['href'])?.toString();
}

String? _hrefByText(dom.Element element, String text) {
  for (final dom.Element link in element.getElementsByTagName('a')) {
    if (link.text.contains(text)) {
      return sisUri(
        link.attributes['href'],
        allows: (String path) => path == '/SLAMS/SLAMS_stuLeave_print.php',
      )?.toString();
    }
  }
  return null;
}
