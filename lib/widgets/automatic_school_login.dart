import 'package:ap_common/ap_common.dart' show ap;
import 'package:flutter/material.dart';
import 'package:nsysu_ap/utils/app_localizations.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/utils/utils.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';

/// Restores the session once for the initial route, independently of which
/// dashboard or navigation shell is displayed inside it.
class AutomaticSchoolLogin extends StatefulWidget {
  const AutomaticSchoolLogin({required this.child, super.key});

  final Widget child;

  @override
  State<AutomaticSchoolLogin> createState() => _AutomaticSchoolLoginState();
}

class _AutomaticSchoolLoginState extends State<AutomaticSchoolLogin> {
  bool _opening = false;

  SchoolLoginSession get _session =>
      ShareDataWidget.of(context)!.data.loginSession;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() async {
      if (!mounted) return;
      final SchoolLoginSession session = _session;
      await session.restoreInBackground();
    });
  }

  Future<void> _confirm(SchoolLoginSession session, int attempt) async {
    if (!mounted || _opening || !session.isCurrentAttempt(attempt)) return;
    setState(() => _opening = true);
    try {
      await Utils.openConfirmForm(
        context,
        username: session.account,
        isCurrentAttempt: () => session.isCurrentAttempt(attempt),
      );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final SchoolLoginSession session = _session;
    final int attempt = session.loginAttempt;
    return Column(
      children: <Widget>[
        Expanded(child: widget.child),
        if (session.needsConfirmation &&
            ModalRoute.isCurrentOf(context) == true)
          SafeArea(
            top: false,
            child: MaterialBanner(
              content: Text(app.pleaseConfirmForm),
              actions: <Widget>[
                TextButton(
                  onPressed: _opening ? null : () => _confirm(session, attempt),
                  child: Text(ap.confirm),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
