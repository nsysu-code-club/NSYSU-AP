import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:nsysu_ap/app.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';

class UserInfoPage extends StatefulWidget {
  const UserInfoPage({super.key, required this.account});

  final String account;

  @override
  State<UserInfoPage> createState() => _UserInfoPageState();
}

class _UserInfoPageState extends State<UserInfoPage> {
  int? _retryingAttempt;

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
    final MyAppState appState = ShareDataWidget.of(context)!.data;
    final SchoolLoginSession session = appState.loginSession;
    final int attempt = session.loginAttempt;
    final UserInfo? profile = session.profile;
    if (session.account != widget.account.trim().toUpperCase() ||
        (profile == null && !session.isAuthenticated)) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(ap.notLogin)),
      );
    }
    if (profile == null) {
      final bool loading =
          _retryingAttempt == attempt ||
          session.progress == SchoolLoginProgress.loadingProfile;
      return Scaffold(
        appBar: AppBar(title: Text(ap.userInfo)),
        body: Center(
          child: loading
              ? CircularProgressIndicator(semanticsLabel: ap.loading)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(ap.noData),
                    TextButton.icon(
                      onPressed: () => _retryProfile(appState, attempt),
                      icon: const Icon(Icons.refresh),
                      label: Text(ap.retry),
                    ),
                  ],
                ),
        ),
      );
    }
    return UserInfoScaffold(
      userInfo: profile,
      onRefresh: session.isAuthenticated
          ? () async {
              if (!session.isCurrentAttempt(attempt)) return null;
              await appState.getUserInfo();
              return session.isCurrentAttempt(attempt) ? session.profile : null;
            }
          : null,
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

  Future<void> _retryProfile(MyAppState appState, int attempt) async {
    final SchoolLoginSession session = appState.loginSession;
    if (_retryingAttempt == attempt ||
        !session.isCurrentAttempt(attempt) ||
        !session.isAuthenticated ||
        session.account != widget.account.trim().toUpperCase()) {
      return;
    }
    setState(() => _retryingAttempt = attempt);
    try {
      await appState.getUserInfo();
    } finally {
      if (mounted && _retryingAttempt == attempt) {
        setState(() => _retryingAttempt = null);
      }
    }
  }

  Future<void> _editEmail(
    SchoolLoginSession session,
    UserInfo profile,
    int attempt,
  ) async {
    if (!session.isCurrentAttempt(attempt) || !session.hasLiveProfile) return;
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
    if (!mounted ||
        newEmail == null ||
        !session.isCurrentAttempt(attempt) ||
        !session.hasLiveProfile ||
        session.profile?.email != profile.email ||
        session.account != widget.account.trim().toUpperCase()) {
      return;
    }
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
    switch (result) {
      case ApiSuccess<UserInfo>():
        UiUtil.instance.showToast(context, ap.updateSuccess);
      case ApiFailure<UserInfo>(:final DioException exception):
        UiUtil.instance.showToast(
          context,
          exception.i18nMessage ?? ap.unknownError,
        );
      case ApiError<UserInfo>(:final GeneralResponse response):
        UiUtil.instance.showToast(context, response.message);
      case null:
        break;
    }
  }
}
