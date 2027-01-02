part of '../student_leave_page.dart';

class _AttachmentTile extends StatelessWidget {
  const _AttachmentTile({
    required this.file,
    required this.hint,
    required this.onPick,
    required this.onRemove,
  });

  final PlatformFile? file;
  final String hint;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final PlatformFile? file = this.file;

    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onPick,
        leading: Icon(
          file == null
              ? Icons.upload_file_outlined
              : Icons.description_outlined,
        ),
        title: Text(
          file?.name ?? app.studentLeavePickAttachment,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(file == null ? hint : formatBytes(file.size)),
        trailing: file == null
            ? const Icon(Icons.chevron_right)
            : IconButton(
                tooltip: app.studentLeaveRemoveAttachment,
                onPressed: onRemove,
                icon: const Icon(Icons.close),
              ),
      ),
    );
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final double kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }
}

class _DateTimeTile extends StatelessWidget {
  const _DateTimeTile({
    required this.title,
    required this.dateTime,
    required this.onTap,
  });

  final String title;
  final DateTime dateTime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final MaterialLocalizations localizations = MaterialLocalizations.of(
      context,
    );
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        leading: const Icon(Icons.calendar_today_outlined),
        title: Text(title, style: theme.textTheme.bodySmall),
        subtitle: Text(
          localizations.formatMediumDate(dateTime),
          style: theme.textTheme.bodyLarge,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(
          localizations.formatTimeOfDay(
            TimeOfDay.fromDateTime(dateTime),
            alwaysUse24HourFormat: true,
          ),
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

Widget _leaveDropdown<T>({
  Key? key,
  required T selected,
  required String label,
  required IconData icon,
  required List<T> options,
  required String Function(T) name,
  required ValueChanged<T?> onChanged,
}) => DropdownButtonFormField<T>(
  key: key,
  initialValue: selected,
  isExpanded: true,
  decoration: InputDecoration(
    border: const OutlineInputBorder(),
    labelText: label,
    prefixIcon: Icon(icon),
  ),
  items: <DropdownMenuItem<T>>[
    for (final T item in options)
      DropdownMenuItem<T>(
        value: item,
        child: Text(name(item), overflow: TextOverflow.ellipsis),
      ),
  ],
  onChanged: onChanged,
);
