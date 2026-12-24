import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';

class UserInfoPage extends StatefulWidget {
  const UserInfoPage({super.key, required this.account});

  final String account;

  @override
  State<UserInfoPage> createState() => _UserInfoPageState();
}

class _UserInfoPageState extends State<UserInfoPage> {
  @override
  void initState() {
    super.initState();
    AnalyticsUtil.instance.setCurrentScreen(
      'UserInfoPage',
      'user_info_page.dart',
    );
  }

  @override
  Widget build(BuildContext context) {
    final SchoolLoginSession session = ShareDataWidget.of(
      context,
    )!.data.loginSession;
    final int attempt = session.loginAttempt;
    final UserInfo? profile = session.profile;
    Future<UserInfo?> refresh() async {
      if (!session.isCurrentAttempt(attempt)) return null;
      await session.refreshProfile();
      return session.isCurrentAttempt(attempt) ? session.profile : null;
    }

    Widget placeholder(Widget body, {String? title}) => Scaffold(
      appBar: AppBar(title: title == null ? null : Text(title)),
      body: Center(child: body),
    );

    if (session.account != widget.account.trim().toUpperCase() ||
        (profile == null && !session.isAuthenticated)) {
      return placeholder(Text(ap.notLogin));
    }
    if (profile == null) {
      void retry() {
        if (session.progress == SchoolLoginProgress.idle) unawaited(refresh());
      }

      return placeholder(
        session.progress == SchoolLoginProgress.loadingProfile
            ? CircularProgressIndicator(semanticsLabel: ap.loading)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(ap.noData),
                  TextButton.icon(
                    onPressed: retry,
                    icon: const Icon(Icons.refresh),
                    label: Text(ap.retry),
                  ),
                ],
              ),
        title: ap.userInfo,
      );
    }
    return UserInfoScaffold(
      userInfo: profile,
      onRefresh: session.isAuthenticated ? refresh : null,
      actions: <Widget>[
        if (session.hasLiveProfile)
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: ap.changeEmail,
            onPressed: () => _editEmail(session, profile, attempt),
          )
        else if (session.progress == SchoolLoginProgress.idle)
          Center(child: Text(ap.offlineMode)),
      ],
    );
  }

  Future<void> _editEmail(
    SchoolLoginSession session,
    UserInfo profile,
    int attempt,
  ) async {
    bool canEdit() =>
        session.canEditProfile(widget.account, attempt) &&
        session.profile?.email == profile.email;
    if (!mounted || !canEdit()) return;
    String email = profile.email ?? '';
    final String? newEmail = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(ap.changeEmail),
        content: TextFormField(
          initialValue: email,
          onChanged: (String value) => email = value,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, email),
            child: Text(ap.confirm),
          ),
        ],
      ),
    );
    if (!mounted || newEmail == null || !canEdit()) return;
    final NavigatorState navigator = Navigator.of(context, rootNavigator: true);
    final DialogRoute<void> saving = DialogRoute<void>(
      context: context,
      builder: (_) =>
          PopScope(canPop: false, child: ProgressDialog(ap.loading)),
      barrierDismissible: false,
    );
    unawaited(navigator.push(saving));
    final ApiResult<UserInfo>? result;
    try {
      result = await session.changeEmail(
        newEmail: newEmail,
        account: widget.account,
        attempt: attempt,
      );
    } finally {
      if (saving.isActive) navigator.removeRoute(saving);
    }
    if (!mounted || !session.isCurrentAttempt(attempt)) return;
    final String? message = switch (result) {
      ApiSuccess<UserInfo>() => ap.updateSuccess,
      ApiFailure<UserInfo>(:final DioException exception) =>
        exception.i18nMessage ?? ap.unknownError,
      ApiError<UserInfo>(:final GeneralResponse response) => response.message,
      null => null,
    };
    if (message != null) UiUtil.instance.showToast(context, message);
  }
}
