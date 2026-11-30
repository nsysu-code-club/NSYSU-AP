import 'package:flutter/material.dart';
import 'package:nsysu_ap/utils/app_localizations.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';

class SchoolLoginProgressBanner extends StatelessWidget {
  const SchoolLoginProgressBanner({
    super.key,
    required this.progress,
    required this.child,
  });

  final SchoolLoginProgress progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        child,
        if (progress != SchoolLoginProgress.idle)
          Positioned(
            top: MediaQuery.paddingOf(context).top + kToolbarHeight + 4,
            left: 12,
            right: 12,
            child: IgnorePointer(
              child: Center(
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Material(
                    color: colors.surfaceContainerHigh.withValues(alpha: 0.9),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: colors.outlineVariant),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          ExcludeSemantics(
                            child: MediaQuery.disableAnimationsOf(context)
                                ? Icon(
                                    Icons.sync,
                                    size: 16,
                                    color: colors.primary,
                                  )
                                : SizedBox.square(
                                    dimension: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colors.primary,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              progress == SchoolLoginProgress.authenticating
                                  ? context.app.signingInPreview
                                  : context.app.updatingProfilePreview,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: colors.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
