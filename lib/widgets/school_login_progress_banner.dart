import 'package:ap_common/ap_common.dart' show ap;
import 'package:flutter/material.dart';
import 'package:nsysu_ap/utils/app_localizations.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';

class SchoolLoginProgressBanner extends StatelessWidget {
  const SchoolLoginProgressBanner({
    super.key,
    required this.progress,
    required this.child,
    this.failure,
    this.onAction,
    this.onDismiss,
  });

  final SchoolLoginProgress progress;
  final Widget child;
  final SchoolLoginFailure? failure;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    if (progress == SchoolLoginProgress.idle && failure == null) {
      return Stack(fit: StackFit.expand, children: <Widget>[child]);
    }
    final AppLocalizations strings = context.app;
    final String label = failure != null
        ? failure!.message
        : progress == SchoolLoginProgress.authenticating
        ? strings.signingInPreview
        : strings.updatingProfilePreview;
    final bool busy = failure == null;
    final String close = MaterialLocalizations.of(context).closeButtonLabel;
    final Widget banner = Material(
      color: Theme.of(
        context,
      ).colorScheme.surfaceContainerHigh.withValues(alpha: busy ? 0.9 : 1),
      borderRadius: BorderRadius.circular(16),
      elevation: 2,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: busy ? 8 : 0),
        child: busy
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (MediaQuery.disableAnimationsOf(context))
                    const Icon(Icons.sync, size: 16)
                  else
                    const SizedBox.square(
                      dimension: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  const SizedBox(width: 8),
                  Flexible(child: Text(label)),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(label),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      TextButton(
                        onPressed: onAction,
                        child: Text(
                          failure!.requiresLogin ? ap.login : ap.retry,
                        ),
                      ),
                      IconButton(
                        onPressed: onDismiss,
                        icon: Icon(Icons.close, semanticLabel: close),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        child,
        Positioned(
          top: MediaQuery.paddingOf(context).top + kToolbarHeight + 4,
          left: 12,
          right: 12,
          child: IgnorePointer(
            ignoring: busy,
            child: Center(child: Semantics(liveRegion: true, child: banner)),
          ),
        ),
      ],
    );
  }
}
