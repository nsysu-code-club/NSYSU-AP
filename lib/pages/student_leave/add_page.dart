part of '../student_leave_page.dart';

class StudentLeaveAddPage extends StatefulWidget {
  const StudentLeaveAddPage({super.key, this.initialConstraints, this.helper});

  final StudentLeaveHelper? helper;
  final StudentLeaveFormConstraints? initialConstraints;

  @override
  State<StudentLeaveAddPage> createState() => _StudentLeaveAddPageState();
}

class _StudentLeaveAddPageState extends State<StudentLeaveAddPage> {
  StudentLeaveHelper get _helper =>
      widget.helper ?? StudentLeaveHelper.instance;

  final TextEditingController _reasonController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late StudentLeaveType _type;
  late DateTime _startDateTime;
  late DateTime _endDateTime;
  PlatformFile? _attachmentFile;
  StudentLeaveFormConstraints? _constraints;
  bool _isLoadingConstraints = true;

  @override
  void initState() {
    super.initState();
    AnalyticsUtil.instance.setCurrentScreen(
      'StudentLeaveAddPage',
      'student_leave_page.dart',
    );
    final StudentLeaveFormConstraints? initialConstraints =
        widget.initialConstraints;
    if (initialConstraints != null) {
      _applyConstraints(initialConstraints);
      _isLoadingConstraints = false;
    } else {
      _loadConstraints();
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final StudentLeaveFormConstraints? constraints = _constraints;
    if (constraints == null) {
      return Scaffold(
        appBar: AppBar(title: Text(app.studentLeaveAdd)),
        body: _isLoadingConstraints
            ? const Center(child: CircularProgressIndicator())
            : InkWell(
                onTap: _loadConstraints,
                child: HintContent(
                  icon: Icons.assignment_late_outlined,
                  content: ap.clickToRetry,
                ),
              ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(app.studentLeaveAdd)),
      body: Column(
        children: <Widget>[
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.only(bottom: 24),
                children: <Widget>[
                  SettingTitle(
                    icon: Icons.description_outlined,
                    text: app.studentLeaveRequestDetails,
                  ),
                  _insetContent(
                    _leaveDropdown<StudentLeaveType>(
                      selected: _type,
                      label: app.studentLeaveType,
                      icon: Icons.category_outlined,
                      options: constraints.leaveTypes,
                      name: _localizedLeaveType,
                      onChanged: (StudentLeaveType? value) {
                        if (value == null) return;
                        setState(() => _type = value);
                      },
                    ),
                  ),
                  SettingTitle(
                    icon: Icons.date_range_outlined,
                    text: app.studentLeavePeriod,
                  ),
                  _insetContent(
                    LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints bounds) {
                        final bool wide = bounds.maxWidth >= 560;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          children: <Widget>[
                            for (final bool isStart in <bool>[true, false])
                              SizedBox(
                                width: wide
                                    ? (bounds.maxWidth - 12) / 2
                                    : bounds.maxWidth,
                                child: _DateTimeTile(
                                  title: isStart
                                      ? app.studentLeaveStart
                                      : app.studentLeaveEnd,
                                  dateTime: isStart
                                      ? _startDateTime
                                      : _endDateTime,
                                  onTap: () => _pickDateTime(isStart: isStart),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  SettingTitle(
                    icon: Icons.edit_note_outlined,
                    text: app.studentLeaveReason,
                  ),
                  _insetContent(_reasonField(constraints)),
                  SettingTitle(
                    icon: Icons.attach_file,
                    text: app.studentLeaveAttachment,
                  ),
                  _insetContent(
                    _AttachmentTile(
                      file: _attachmentFile,
                      hint: _attachmentHint(constraints),
                      onPick: _pickAttachment,
                      onRemove: () => setState(() => _attachmentFile = null),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _ActionBar(
            icon: Icons.arrow_forward,
            label: app.studentLeaveSubmit,
            duration: _endDateTime.difference(_startDateTime),
            onPressed: _submit,
          ),
        ],
      ),
    );
  }

  Widget _reasonField(StudentLeaveFormConstraints constraints) {
    final int limit = constraints.maxReasonLength;
    final Color error = Theme.of(context).colorScheme.error;
    return TextFormField(
      controller: _reasonController,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      maxLength: limit,
      buildCounter:
          (
            BuildContext context, {
            required int currentLength,
            required bool isFocused,
            required int? maxLength,
          }) {
            final int used = constraints.reasonLength(_reasonController.text);
            return Text(
              '$used / $limit',
              style: used > limit ? TextStyle(color: error) : null,
            );
          },
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        hintText: app.studentLeaveReasonHint,
        alignLabelWithHint: true,
      ),
      textInputAction: TextInputAction.newline,
      minLines: 3,
      maxLines: 5,
      validator: (String? value) {
        final String reason = (value ?? '').trim();
        if (reason.isEmpty) return ap.doNotEmpty;
        final int used = constraints.reasonLength(reason);
        return used > limit
            ? '${app.studentLeaveReason} ($used / $limit)'
            : null;
      },
    );
  }

  Future<void> _loadConstraints() async {
    setState(() => _isLoadingConstraints = true);
    final StudentLeaveFormConstraints? data = await _leaveData(
      context,
      _helper.getLeaveFormConstraints(
        username: SelcrsHelper.instance.username,
        password: SelcrsHelper.instance.password,
      ),
    );
    if (!mounted) return;
    setState(() {
      _isLoadingConstraints = false;
      if (data != null) _applyConstraints(data);
    });
  }

  void _applyConstraints(StudentLeaveFormConstraints constraints) {
    _constraints = constraints;
    _attachmentFile = null;
    _type = constraints.leaveTypes.firstWhere(
      (StudentLeaveType type) => type.code == '12',
      orElse: () => constraints.leaveTypes.first,
    );

    DateTime day = _clampDay(
      DateTime.now(),
      constraints.firstStartDate,
      constraints.lastStartDate,
    );
    // Only the last end date can have no valid start times.
    if (constraints.startsOn(day).isEmpty) {
      day = DateTime(day.year, day.month, day.day - 1);
    }
    final Iterable<DateTime> starts = constraints.startsOn(day);
    _startDateTime = starts.firstWhere(
      (DateTime t) => leaveTime(t) == '09:00',
      orElse: () => starts.first,
    );
    _endDateTime = constraints.nextEnd(_startDateTime);
  }

  static DateTime _clampDay(DateTime value, DateTime first, DateTime last) {
    final DateTime day = DateUtils.dateOnly(value);
    if (day.isBefore(first)) return first;
    return day.isAfter(last) ? last : day;
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final StudentLeaveFormConstraints? constraints = _constraints;
    if (constraints == null) return;
    final DateTime current = isStart ? _startDateTime : _endDateTime;
    final DateTime firstDate = isStart
        ? constraints.firstStartDate
        : constraints.firstEndDay(_startDateTime);
    final DateTime lastDate = isStart
        ? constraints.lastStartDate
        : constraints.lastEndDate;
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: _clampDay(current, firstDate, lastDate),
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (date == null || !mounted) return;
    final List<DateTime> availableTimes =
        (isStart
                ? constraints.startsOn(date)
                : constraints.endsOn(date, _startDateTime))
            .toList();
    if (availableTimes.isEmpty) {
      UiUtil.instance.showToast(context, app.studentLeaveTimeInvalid);
      return;
    }
    final int? index = await OptionPickerBottomSheet.show(
      context: context,
      options: <PickerOption>[
        for (final DateTime time in availableTimes)
          PickerOption(label: leaveTime(time)),
      ],
      selectedValue: availableTimes.indexWhere(
        (DateTime t) => leaveTime(t) == leaveTime(current),
      ),
      title: isStart ? app.studentLeaveStart : app.studentLeaveEnd,
    );
    if (index == null || !mounted) return;
    final DateTime value = availableTimes[index];
    setState(() {
      if (isStart) {
        _startDateTime = value;
        if (!_endDateTime.isAfter(_startDateTime)) {
          _endDateTime = constraints.nextEnd(_startDateTime);
        }
      } else {
        _endDateTime = value;
      }
    });
  }

  Future<void> _pickAttachment() async {
    final StudentLeaveFormConstraints? constraints = _constraints;
    if (constraints == null) return;
    final FilePickerResult? result;
    try {
      result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: constraints.allowedAttachmentExtensions,
        withData: kIsWeb,
      );
    } on Exception {
      if (mounted) {
        UiUtil.instance.showToast(
          context,
          app.studentLeaveAttachmentUnavailable,
        );
      }
      return;
    }
    if (!mounted || result == null || result.files.isEmpty) return;
    final PlatformFile file = result.files.first;
    if ((file.path == null && file.bytes == null) ||
        file.size <= 0 ||
        !constraints.allowsAttachmentFileName(file.name)) {
      UiUtil.instance.showToast(context, app.studentLeaveAttachmentUnavailable);
      return;
    }
    if (file.size > constraints.maxAttachmentBytes) {
      _showConstraintIssue(
        StudentLeaveRequestIssue.attachmentTooLarge,
        constraints,
      );
      return;
    }
    setState(() => _attachmentFile = file);
  }

  Future<void> _submit() async {
    final StudentLeaveFormConstraints? constraints = _constraints;
    if (constraints == null) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final StudentLeaveRequest request = StudentLeaveRequest(
      type: _type,
      startDateTime: _startDateTime,
      endDateTime: _endDateTime,
      reason: _reasonController.text.trim(),
      attachment: _attachment(),
    );
    final StudentLeaveRequestIssue? issue = constraints.validate(
      request,
      attachmentSizeBytes: _attachmentFile?.size,
    );
    if (issue != null) {
      _showConstraintIssue(issue, constraints);
      return;
    }
    final StudentLeavePreviewResult? data = await _leaveData(
      context,
      _helper.previewLeave(
        username: SelcrsHelper.instance.username,
        password: SelcrsHelper.instance.password,
        request: request,
      ),
      progress: app.studentLeaveSubmitting,
      errorMessages: <int, String>{
        StudentLeaveHelper.attachmentUnavailableCode:
            app.studentLeaveAttachmentUnavailable,
      },
    );
    if (!mounted || data == null) return;
    final bool? submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            StudentLeaveResultPage(previewResult: data, helper: _helper),
      ),
    );
    if (mounted && submitted == true) Navigator.of(context).pop(true);
  }

  void _showConstraintIssue(
    StudentLeaveRequestIssue issue,
    StudentLeaveFormConstraints constraints,
  ) {
    final String message = switch (issue) {
      StudentLeaveRequestIssue.invalidDateRange ||
      StudentLeaveRequestIssue.invalidTime => app.studentLeaveTimeInvalid,
      StudentLeaveRequestIssue.attachmentTooLarge =>
        app.studentLeaveAttachmentTooLarge(
          maxSize: _AttachmentTile.formatBytes(constraints.maxAttachmentBytes),
        ),
      StudentLeaveRequestIssue.invalidAttachment ||
      StudentLeaveRequestIssue.emptyAttachment =>
        app.studentLeaveAttachmentUnavailable,
      StudentLeaveRequestIssue.invalidLeaveClass ||
      StudentLeaveRequestIssue.invalidLeaveType ||
      StudentLeaveRequestIssue.emptyReason ||
      StudentLeaveRequestIssue.reasonTooLong => ap.somethingError,
    };
    UiUtil.instance.showToast(context, message);
  }

  StudentLeaveAttachment? _attachment() {
    final PlatformFile? file = _attachmentFile;
    if (file == null) return null;
    return StudentLeaveAttachment(
      fileName: file.name,
      filePath: file.path,
      bytes: file.bytes,
    );
  }

  String _attachmentHint(StudentLeaveFormConstraints constraints) {
    final String extensions = constraints.allowedAttachmentExtensions
        .map((String value) => value.toUpperCase())
        .join(', ');
    final String size = _AttachmentTile.formatBytes(
      constraints.maxAttachmentBytes,
    );
    return '${app.studentLeaveAttachmentHint} ($extensions, $size)';
  }
}
