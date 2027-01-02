part of '../student_leave_page.dart';

class StudentLeaveResultPage extends StatefulWidget {
  const StudentLeaveResultPage({
    super.key,
    this.previewResult,
    this.submitResult,
    this.helper,
  }) : assert(
         previewResult != null || submitResult != null,
         'Either previewResult or submitResult must be provided.',
       );

  final StudentLeavePreviewResult? previewResult;
  final StudentLeaveSubmitResult? submitResult;
  final StudentLeaveHelper? helper;

  @override
  State<StudentLeaveResultPage> createState() => _StudentLeaveResultPageState();
}

class _StudentLeaveResultPageState extends State<StudentLeaveResultPage> {
  bool _confirmAttempted = false;
  StudentLeaveSubmitResult? _rejectedResult;

  @override
  Widget build(BuildContext context) {
    final StudentLeaveSubmitResult? submitResult =
        _rejectedResult ?? widget.submitResult;
    final StudentLeaveConfirmation confirmation =
        submitResult?.confirmation ?? widget.previewResult!.confirmation;
    final StudentLeaveConfirmForm? confirmForm = submitResult == null
        ? widget.previewResult?.confirmForm
        : null;
    final Iterable<String> messages = confirmForm == null
        ? confirmation.messages
        : _previewMessages(confirmation);
    return Scaffold(
      appBar: AppBar(title: Text(app.studentLeaveResult)),
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 24.0),
              children: <Widget>[
                _ConfirmationHeader(submitResult),
                if (confirmForm != null && confirmation.noticeLines.isNotEmpty)
                  Card.outlined(
                    clipBehavior: Clip.antiAlias,
                    child: ExpansionTile(
                      initiallyExpanded: true,
                      leading: const Icon(Icons.info_outline),
                      title: Text(app.studentLeaveNoticeTitle),
                      children: <Widget>[
                        for (final String line in confirmation.noticeLines)
                          ListTile(
                            leading: const Icon(Icons.info_outline, size: 18),
                            title: Text(line),
                          ),
                      ],
                    ),
                  ),
                if (messages.isNotEmpty)
                  Card.outlined(
                    child: ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 6,
                        children: <Widget>[
                          for (final String message in messages) Text(message),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                for (final StudentLeaveConfirmationSection section
                    in confirmation.sections) ...<Widget>[
                  if (section.title.trim().isNotEmpty)
                    Text(
                      _localizedConfirmationText(section.title),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  Card.outlined(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      child: Column(
                        children: <Widget>[
                          for (final StudentLeaveConfirmationField field
                              in section.fields)
                            _ConfirmationFieldRow(field: field),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                if (!confirmation.hasStructuredData)
                  Card.outlined(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SelectableText(
                        confirmation.rawText.isEmpty
                            ? ap.noData
                            : confirmation.rawText,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (confirmForm != null)
            _ActionBar(
              icon: Icons.check,
              label: app.studentLeaveFinalSubmit,
              onPressed: _confirmAttempted ? null : () => _confirm(confirmForm),
            ),
        ],
      ),
    );
  }

  Future<void> _confirm(StudentLeaveConfirmForm confirmForm) async {
    if (_confirmAttempted) return;
    final bool confirmed = await _confirmAction(
      context,
      app.studentLeaveSubmitConfirmTitle,
      app.studentLeaveSubmitConfirmContent,
    );
    if (!mounted || !confirmed || _confirmAttempted) return;
    setState(() => _confirmAttempted = true);
    final StudentLeaveSubmitResult? data = await _leaveData(
      context,
      (widget.helper ?? StudentLeaveHelper.instance).confirmLeave(
        confirmForm: confirmForm,
      ),
      progress: app.studentLeaveSubmitting,
      failure: app.studentLeaveSubmitFailed,
      onFailure: (DioException error) {
        // The confirmation is single-use. Keep the draft for a new preview.
        if (error.type == DioExceptionType.connectionTimeout &&
            ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pop(false);
        }
      },
    );
    if (!mounted || data == null) return;
    final bool? looksSuccessful = data.looksSuccessful;
    if (looksSuccessful == false) {
      setState(() => _rejectedResult = data);
      return;
    }
    if (looksSuccessful == null) {
      _showUnknownResult(context, app.studentLeaveSubmitUnknownResult);
    } else {
      UiUtil.instance.showToast(context, app.studentLeaveSubmitSuccess);
    }
    Navigator.of(context).pop(true);
  }
}

Iterable<String> _previewMessages(StudentLeaveConfirmation confirmation) {
  final Set<String> shown = <String>{
    ...confirmation.noticeLines,
    for (final StudentLeaveConfirmationSection section in confirmation.sections)
      section.title,
  };
  final RegExp instruction = RegExp(r'^請確認假單資料[。！!]?$');
  return confirmation.messages.toSet().where(
    (String message) =>
        !shown.contains(message) && !instruction.hasMatch(message),
  );
}

class _ConfirmationHeader extends StatelessWidget {
  const _ConfirmationHeader(this.submitResult);

  final StudentLeaveSubmitResult? submitResult;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final (
      Color background,
      Color foreground,
      IconData icon,
      String title,
    ) = submitResult == null
        ? (
            colors.primaryContainer,
            colors.onPrimaryContainer,
            Icons.fact_check_outlined,
            app.studentLeaveFinalCheck,
          )
        : switch (submitResult?.looksSuccessful) {
            false => (
              colors.errorContainer,
              colors.onErrorContainer,
              Icons.error_outline,
              app.studentLeaveSubmitFailedTitle,
            ),
            null => (
              colors.tertiaryContainer,
              colors.onTertiaryContainer,
              Icons.help_outline,
              app.studentLeaveSubmitUnknownTitle,
            ),
            true => (
              colors.secondaryContainer,
              colors.onSecondaryContainer,
              Icons.check_circle_outline,
              app.studentLeaveSubmitSuccess,
            ),
          };
    return Card(
      color: background,
      elevation: 0,
      child: ListTile(
        leading: Icon(icon, color: foreground),
        title: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _ConfirmationFieldRow extends StatelessWidget {
  const _ConfirmationFieldRow({required this.field});

  final StudentLeaveConfirmationField field;

  @override
  Widget build(BuildContext context) {
    final String label = _localizedConfirmationText(field.label);
    // Only known categorical fields contain translated SIS labels.
    final String value = switch (field.label) {
      '假別' ||
      '課程審核' ||
      '導師審核' ||
      '系主任審核' ||
      '證明文件' => _localizedConfirmationText(field.value),
      _ => field.value,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: TextStyle(color: Theme.of(context).colorScheme.outline),
            ),
          ),
          const SizedBox(width: 12.0),
          Expanded(child: SelectableText(value)),
        ],
      ),
    );
  }
}
