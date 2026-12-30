part of '../student_leave_page.dart';

class _LeaveRecordCard extends StatelessWidget {
  const _LeaveRecordCard({
    required this.record,
    required this.isDeleting,
    required this.isOpeningProof,
    this.onOpenProof,
    this.onDelete,
  });

  final StudentLeaveRecord record;
  final bool isDeleting;
  final bool isOpeningProof;
  final VoidCallback? onOpenProof;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final StudentLeaveReviewStatus overallTone =
        resolveStudentLeaveOverallStatus(record);
    final String? proofUrl = record.proofUrl;

    final ColorScheme colors = theme.colorScheme;
    final TextStyle? detail = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              dense: true,
              visualDensity: VisualDensity.compact,
              title: Text(
                _localizedConfirmationText(record.category),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                app.studentLeaveYearSemester(
                  year: record.schoolYear,
                  semester: record.semester,
                ),
              ),
              trailing: _StatusBadge(tone: overallTone),
            ),
            InfoRow(
              icon: Icons.calendar_month_outlined,
              title: app.studentLeavePeriod,
              value: record.dateRange.isEmpty ? '-' : record.dateRange,
            ),
            _insetContent(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Divider(),
                  Text(
                    app.studentLeaveReviewProgress,
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  _ReviewStatusRow(
                    label: app.studentLeaveTutorStatus,
                    value: _localizedConfirmationText(record.tutorStatus),
                  ),
                  _ReviewStatusRow(
                    label: app.studentLeaveChairStatus,
                    value: _localizedConfirmationText(record.chairStatus),
                  ),
                  _ReviewStatusRow(
                    label: app.studentLeaveInstructorStatus,
                    value: _localizedConfirmationText(record.instructorStatus),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Icon(Icons.tag, size: 16, color: colors.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          record.number.isEmpty ? '-' : record.number,
                          style: detail,
                        ),
                      ),
                      if (record.proofText.isNotEmpty ||
                          proofUrl != null) ...<Widget>[
                        Icon(
                          Icons.attach_file,
                          size: 16,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            _localizedConfirmationText(record.proofText),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: detail,
                          ),
                        ),
                        if (proofUrl != null)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: app.studentLeaveOpenAttachment,
                            onPressed: isOpeningProof ? null : onOpenProof,
                            icon: isOpeningProof
                                ? _spinner
                                : const Icon(Icons.open_in_new, size: 20),
                          ),
                      ],
                    ],
                  ),
                  if (onDelete != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: isDeleting ? null : onDelete,
                        icon: isDeleting
                            ? _spinner
                            : const Icon(Icons.delete_outline),
                        label: Text(
                          isDeleting
                              ? app.studentLeaveDeleting
                              : app.studentLeaveDelete,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const Widget _spinner = SizedBox.square(
    dimension: 18,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}

class _ReviewStatusRow extends StatelessWidget {
  const _ReviewStatusRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final StudentLeaveReviewStatus tone = resolveStudentLeaveReviewStatus(
      value,
    );
    final _ToneStyle style = _toneStyle(context, tone);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 14,
            backgroundColor: style.background,
            child: Icon(style.icon, size: 16, color: style.foreground),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: style.foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.tone});

  final StudentLeaveReviewStatus tone;

  @override
  Widget build(BuildContext context) {
    final _ToneStyle style = _toneStyle(context, tone);
    return Chip(
      backgroundColor: style.background,
      side: BorderSide.none,
      avatar: Icon(style.icon, size: 16, color: style.foreground),
      label: Text(
        _statusLabel(tone),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: style.foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

typedef _ToneStyle = ({Color background, Color foreground, IconData icon});

_ToneStyle _toneStyle(BuildContext context, StudentLeaveReviewStatus tone) {
  final ColorScheme colors = Theme.of(context).colorScheme;
  return switch (tone) {
    StudentLeaveReviewStatus.approved => (
      background: colors.primaryContainer,
      foreground: colors.onPrimaryContainer,
      icon: Icons.check_circle_outline,
    ),
    StudentLeaveReviewStatus.pending => (
      background: colors.tertiaryContainer,
      foreground: colors.onTertiaryContainer,
      icon: Icons.schedule,
    ),
    StudentLeaveReviewStatus.rejected => (
      background: colors.errorContainer,
      foreground: colors.onErrorContainer,
      icon: Icons.error_outline,
    ),
    StudentLeaveReviewStatus.noReview => (
      background: colors.surfaceContainerHighest,
      foreground: colors.onSurfaceVariant,
      icon: Icons.remove_circle_outline,
    ),
    StudentLeaveReviewStatus.unknown => (
      background: colors.surfaceContainerHighest,
      foreground: colors.onSurfaceVariant,
      icon: Icons.help_outline,
    ),
  };
}

String _statusLabel(StudentLeaveReviewStatus tone) => switch (tone) {
  StudentLeaveReviewStatus.approved => app.studentLeaveStatusApproved,
  StudentLeaveReviewStatus.pending => app.studentLeaveStatusPending,
  StudentLeaveReviewStatus.rejected => app.studentLeaveStatusRejected,
  StudentLeaveReviewStatus.noReview => app.studentLeaveStatusNoReview,
  StudentLeaveReviewStatus.unknown => app.studentLeaveStatusUnknown,
};
