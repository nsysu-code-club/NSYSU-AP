part of 'student_leave_parser.dart';

dom.Element? _sisForm(dom.Document document, String expectedPath) {
  return document
      .querySelectorAll('form')
      .where(
        (dom.Element form) =>
            sisUri(
              form.attributes['action'],
              allows: (String path) => path == expectedPath,
            ) !=
            null,
      )
      .singleOrNull;
}

StudentLeaveFormConstraints? parseStudentLeaveFormConstraints(String html) {
  final dom.Document document = _sisDocument(html);
  final dom.Element? form = _sisForm(
    document,
    '/SLAMS/SLAMS_stuLeave_add_view.php',
  );
  if (form == null) return null;
  dom.Element? control(String selector) {
    final List<dom.Element> nested = form.querySelectorAll(selector);
    // Malformed SIS tables can leave controls outside every form.
    return (nested.isEmpty ? document.querySelectorAll(selector) : nested)
        .where((dom.Element element) => _eligibleControl(element, form))
        .singleOrNull;
  }

  final dom.Element? leaveTypeSelect = control('select[name="class_name"]');
  if (leaveTypeSelect == null) return null;
  final List<StudentLeaveType> leaveTypes = <StudentLeaveType>[];
  final Set<String> codes = <String>{};
  for (final dom.Element option
      in leaveTypeSelect.querySelectorAll('option').where(_isEnabledOption)) {
    final String code = (option.attributes['value'] ?? '').trim();
    if (code.isEmpty) continue;
    final String name = _cleanText(option.text).split('(').first.trim();
    if (name.isEmpty || !codes.add(code)) return null;
    leaveTypes.add(StudentLeaveType(code: code, name: name));
  }

  final dom.Element? startDateInput = control('input[name="start_date"]');
  final dom.Element? endDateInput = control('input[name="end_date"]');
  if (startDateInput == null || endDateInput == null) return null;
  final DateTime? firstDate = _parseSisDate(startDateInput.attributes['min']);
  final DateTime? lastDate = _parseSisDate(
    startDateInput.attributes['max'] ?? endDateInput.attributes['max'],
  );
  // SIS datechange('date', start) replaces end_date.min with the selected
  // start date. Its initial min is not a fixed limit on retrospective leave.
  // The picker and request validation enforce end > start separately.
  final DateTime? lastEndDate = _parseSisDate(
    endDateInput.attributes['max'] ?? startDateInput.attributes['max'],
  );
  final reasonLimit = _reasonLimit(control('textarea[name="sla_cont"]'));
  final List<String> allowedExtensions = _attachmentExtensions(
    control('input[name="upload_file"]'),
    document,
  );
  final int? maxAttachmentBytes = _maxAttachmentBytes(document);
  if (firstDate == null ||
      lastDate == null ||
      lastEndDate == null ||
      reasonLimit == null ||
      allowedExtensions.singleOrNull != 'pdf' ||
      maxAttachmentBytes == null) {
    return null;
  }

  // Use the model's range, time and size checks for SIS constraints too.
  try {
    return StudentLeaveFormConstraints(
      leaveTypes: leaveTypes,
      firstStartDate: firstDate,
      lastStartDate: lastDate,
      firstEndDate: firstDate,
      lastEndDate: lastEndDate,
      startTimes: _selectValues(control('select[name="start_time"]')),
      endTimes: _selectValues(control('select[name="end_time"]')),
      maxReasonLength: reasonLimit.limit,
      reasonLengthInCodeUnits: reasonLimit.codeUnits,
      allowedAttachmentExtensions: allowedExtensions,
      maxAttachmentBytes: maxAttachmentBytes,
    );
    // Malformed SIS values violate the model constructor’s argument contract.
    // ignore: avoid_catching_errors
  } on ArgumentError {
    return null;
  }
}

StudentLeaveConfirmForm? parseStudentLeaveConfirmForm(String html) =>
    _confirmForm(_sisDocument(html));

StudentLeaveConfirmForm? _confirmForm(dom.Document document) {
  final dom.Element? form = _sisForm(document, confirmPath);
  if (form == null) return null;
  final Map<String, String>? fields = _extractFormFields(form);
  if (fields == null) return null;
  const Set<String> requiredFields = <String>{
    'Lclass',
    'sub_Lclass',
    's_date',
    's_time',
    'e_date',
    'e_time',
  };
  for (final String name in requiredFields) {
    if ((fields[name] ?? '').trim().isEmpty) return null;
    final Iterable<dom.Element> controls = form
        .querySelectorAll('[name="$name"]')
        .where(
          (dom.Element element) => _isSuccessfulFormControl(element, form),
        );
    if (controls.length != 1) return null;
  }
  return StudentLeaveConfirmForm(
    action: form.attributes['action']!,
    fields: Map<String, String>.unmodifiable(fields),
  );
}

Map<String, String>? _extractFormFields(dom.Element form) {
  final Map<String, String> fields = <String, String>{};
  for (final dom.Element control in form.querySelectorAll(
    'input, textarea, select',
  )) {
    final String? name = control.attributes['name'];
    if (name == null ||
        name.isEmpty ||
        !_isSuccessfulFormControl(control, form)) {
      continue;
    }
    final String value;
    if (control.localName == 'select') {
      final List<dom.Element> options = control.querySelectorAll('option');
      final List<dom.Element> selected = options
          .where(
            (dom.Element option) => option.attributes.containsKey('selected'),
          )
          .toList();
      final bool multiple = control.attributes.containsKey('multiple');
      final Iterable<dom.Element> enabled =
          (selected.isEmpty && !multiple ? options : selected).where(
            _isEnabledOption,
          );
      if (multiple && enabled.length > 1) return null;
      final dom.Element? option = enabled.firstOrNull;
      if (option == null) continue;
      value = option.attributes['value'] ?? option.text;
    } else if (control.localName == 'textarea') {
      value = control.text;
    } else {
      final String type = (control.attributes['type'] ?? '').toLowerCase();
      value =
          control.attributes['value'] ??
          (type == 'checkbox' || type == 'radio' ? 'on' : '');
    }
    if (fields.containsKey(name)) return null;
    fields[name] = value;
  }
  return fields;
}

bool _eligibleControl(dom.Element element, dom.Element form) {
  final String? formOwner = element.attributes['form'];
  if (formOwner != null && (formOwner.isEmpty || form.id != formOwner)) {
    return false;
  }
  if (element.attributes.containsKey('disabled')) return false;
  dom.Element? ancestor = element.parent;
  while (ancestor != null) {
    if (ancestor.localName == 'fieldset' &&
        ancestor.attributes.containsKey('disabled')) {
      return false;
    }
    if (formOwner == null && ancestor.localName == 'form' && ancestor != form) {
      return false;
    }
    ancestor = ancestor.parent;
  }
  return true;
}

bool _isSuccessfulFormControl(dom.Element element, dom.Element form) {
  if (!_eligibleControl(element, form)) return false;
  if (element.localName != 'input') return true;
  final String type = (element.attributes['type'] ?? 'text').toLowerCase();
  if (<String>{'button', 'file', 'image', 'reset', 'submit'}.contains(type)) {
    return false;
  }
  if ((type == 'radio' || type == 'checkbox') &&
      element.attributes['checked'] == null) {
    return false;
  }
  return true;
}

bool _isEnabledOption(dom.Element option) {
  if (option.attributes['disabled'] != null) return false;
  dom.Element? ancestor = option.parent;
  while (ancestor != null && ancestor.localName != 'select') {
    if (ancestor.localName == 'optgroup' &&
        ancestor.attributes['disabled'] != null) {
      return false;
    }
    ancestor = ancestor.parent;
  }
  return true;
}

DateTime? _parseSisDate(String? value) {
  if (value == null) return null;
  final RegExpMatch? match = RegExp(
    r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})$',
  ).firstMatch(value.trim());
  if (match == null) return null;
  final int year = int.parse(match.group(1)!);
  final int month = int.parse(match.group(2)!);
  final int day = int.parse(match.group(3)!);
  final DateTime result = DateTime(year, month, day);
  if (result.year != year || result.month != month || result.day != day) {
    return null;
  }
  return result;
}

List<String> _selectValues(dom.Element? select) {
  if (select == null) return const <String>[];
  final Set<String> values = <String>{};
  for (final dom.Element option in select.querySelectorAll('option')) {
    if (!_isEnabledOption(option)) continue;
    final String value = (option.attributes['value'] ?? '').trim();
    if (isLeaveTime(value)) values.add(value);
  }
  return values.toList();
}

({int limit, bool codeUnits})? _reasonLimit(dom.Element? reasonField) {
  if (reasonField == null) return null;
  final int? attributeValue = int.tryParse(
    reasonField.attributes['maxlength'] ?? '',
  );
  if (attributeValue != null && attributeValue >= 0) {
    return (limit: attributeValue, codeUnits: true);
  }

  final String hint = <String>[
    reasonField.attributes['placeholder'] ?? '',
    reasonField.parent?.text ?? '',
  ].join(' ');
  final int? limit = int.tryParse(
    RegExp(r'(\d+)\s*字').firstMatch(hint)?.group(1) ?? '',
  );
  return limit == null ? null : (limit: limit, codeUnits: false);
}

List<String> _attachmentExtensions(
  dom.Element? attachmentInput,
  dom.Document document,
) {
  if (attachmentInput == null) return const <String>[];
  final Set<String> extensions = <String>{};
  final String accept = attachmentInput.attributes['accept'] ?? '';
  for (final String value in accept.split(',')) {
    final String normalized = value.trim().toLowerCase();
    if (normalized.startsWith('.') && normalized.length > 1) {
      extensions.add(normalized.substring(1));
    } else if (normalized == 'application/pdf') {
      extensions.add('pdf');
    }
  }
  if (extensions.isEmpty &&
      (document.body?.text ?? '').toUpperCase().contains('PDF')) {
    extensions.add('pdf');
  }
  return extensions.toList();
}

int? _maxAttachmentBytes(dom.Document document) {
  const int hardMaximumBytes = 10 * 1024 * 1024;
  final String scripts = document
      .querySelectorAll('script')
      .map((dom.Element script) => script.text)
      .join('\n');
  final RegExpMatch? scriptLimit = RegExp(
    r'maxSize\s*=\s*(\d+(?:\.\d+)?)\s*\*\s*1024\s*\*\s*1024',
  ).firstMatch(scripts);
  final double? scriptMegabytes = double.tryParse(scriptLimit?.group(1) ?? '');
  if (scriptMegabytes != null && scriptMegabytes > 0) {
    return (scriptMegabytes * 1024 * 1024).round().clamp(1, hardMaximumBytes);
  }

  final RegExpMatch? visibleLimit = RegExp(
    r'(\d+(?:\.\d+)?)\s*MB',
    caseSensitive: false,
  ).firstMatch(_cleanText(document.body?.text ?? ''));
  final double? visibleMegabytes = double.tryParse(
    visibleLimit?.group(1) ?? '',
  );
  if (visibleMegabytes == null || visibleMegabytes <= 0) return null;
  return (visibleMegabytes * 1024 * 1024).round().clamp(1, hardMaximumBytes);
}
