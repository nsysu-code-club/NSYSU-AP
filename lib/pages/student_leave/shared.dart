part of '../student_leave_page.dart';

// SettingTitle and InfoRow already include this horizontal inset.
Widget _insetContent(Widget child) =>
    Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: child);

void _showUnknownResult(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
    );
}

Future<bool> _confirmAction(
  BuildContext context,
  String title,
  String content,
) async {
  bool confirmed = false;
  await showDialog<void>(
    context: context,
    builder: (_) => YesNoDialog(
      title: title,
      contentWidget: Text(content),
      leftActionText: app.optionCancel,
      rightActionText: app.optionComfirm,
      rightActionFunction: () => confirmed = true,
    ),
  );
  return confirmed;
}

Future<T?> _leaveData<T>(
  BuildContext context,
  Future<ApiResult<T>> request, {
  String? progress,
  String? failure,
  Map<int, String> errorMessages = const <int, String>{},
  bool reportLoginError = true,
  void Function(DioException)? onFailure,
}) async {
  final NavigatorState navigator = Navigator.of(context, rootNavigator: true);
  final DialogRoute<void>? dialog = progress == null
      ? null
      : DialogRoute<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) =>
              PopScope(canPop: false, child: ProgressDialog(progress)),
        );
  if (dialog != null) unawaited(navigator.push(dialog));
  final ApiResult<T> result;
  try {
    result = await request;
  } finally {
    // Only dismiss this request's dialog, even if another route opened.
    if (dialog != null && dialog.isActive) navigator.removeRoute(dialog);
  }
  if (!context.mounted) return null;
  switch (result) {
    case ApiSuccess<T>(:final T data):
      return data;
    case ApiError<T>(:final GeneralResponse response):
      UiUtil.instance.showToast(
        context,
        reportLoginError && response.statusCode == 401
            ? app.studentLeaveLoginFailed
            : errorMessages[response.statusCode] ?? ap.somethingError,
      );
    case ApiFailure<T>(:final DioException exception):
      UiUtil.instance.showToast(
        context,
        exception.i18nMessage ?? failure ?? ap.somethingError,
      );
      onFailure?.call(exception);
  }
  return null;
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.duration,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Duration? duration;

  @override
  Widget build(BuildContext context) {
    final Widget button = FilledButton.icon(
      icon: Icon(icon),
      label: Text(label),
      onPressed: onPressed,
    );
    final Duration? value = duration;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        minimum: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: SizedBox(
          width: double.infinity,
          child: value == null
              ? button
              : Row(
                  children: <Widget>[
                    const Icon(Icons.schedule, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        app.studentLeaveDuration(
                          duration: _formatDuration(value),
                        ),
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ),
                    button,
                  ],
                ),
        ),
      ),
    );
  }
}

bool get _isEnglish =>
    nsysu_l10n.LocaleSettings.currentLocale == nsysu_l10n.AppLocale.en;

String _localizedConfirmationText(String text) {
  final String cleaned = text.trim();
  if (_isEnglish) {
    const Map<String, String> titleMap = <String, String>{
      '請假期間課程名稱': 'Courses During Leave',
      '證明文件': 'Certified documents',
      '無': 'None',
      '未確認': 'Unconfirmed',
      '不須確認': 'Not required',
      '檢視': 'View',
      '空': 'Empty',
    };
    if (titleMap.containsKey(cleaned)) return titleMap[cleaned]!;
  }
  final RegExpMatch? match = RegExp(
    r'^(.+?)\s*\(([^()]*)\)$',
  ).firstMatch(cleaned);
  if (match == null) return cleaned;
  final String chinese = match.group(1)!.trim();
  final String english = match.group(2)!.trim();
  final bool isKnown = StudentLeaveType.values.any(
    (StudentLeaveType type) => type.name == chinese,
  );
  if (!isKnown || english.isEmpty) return cleaned;
  return _isEnglish ? english : chinese;
}

String _formatDuration(Duration duration) {
  final Duration safeDuration = duration.isNegative ? Duration.zero : duration;
  final int hours = safeDuration.inHours;
  final int minutes = safeDuration.inMinutes.remainder(60);
  if (hours == 0) return _isEnglish ? '${minutes}m' : '$minutes 分鐘';
  if (minutes == 0) return _isEnglish ? '${hours}h' : '$hours 小時';
  return _isEnglish ? '${hours}h ${minutes}m' : '$hours 小時 $minutes 分鐘';
}

String _localizedLeaveType(StudentLeaveType type) {
  if (!_isEnglish) return type.name;
  return switch (type.code) {
    '11' => 'Official leave',
    '12' => 'Personal leave',
    '13' => 'Sick leave',
    '14' => 'Bereavement leave',
    '15' => 'Menstrual leave',
    '16' => 'Marriage leave',
    '17' => 'Maternity leave',
    '18' => 'Family care leave',
    '19' => 'Other',
    '20' => 'Mental health leave',
    '21' => 'COVID-19 related',
    '22' => 'Indigenous ceremonial leave',
    _ => type.name,
  };
}
