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
  bool _retrying = false;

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
          _retrying || session.progress == SchoolLoginProgress.loadingProfile;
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
                      onPressed: () => _retryProfile(appState),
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
              await appState.getUserInfo();
              return session.profile;
            }
          : null,
      actions: <Widget>[
        if (session.isAuthenticated)
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: ap.changeEmail,
            onPressed: () => _editEmail(session, profile),
          )
        else if (session.progress == SchoolLoginProgress.idle)
          Center(child: Text(ap.offlineMode)),
      ],
    );
  }

  Future<void> _retryProfile(MyAppState appState) async {
    final SchoolLoginSession session = appState.loginSession;
    if (_retrying ||
        !session.isAuthenticated ||
        session.account != widget.account.trim().toUpperCase()) {
      return;
    }
    setState(() => _retrying = true);
    try {
      await appState.getUserInfo();
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  Future<void> _editEmail(SchoolLoginSession session, UserInfo profile) async {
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
        !session.isAuthenticated ||
        session.account != widget.account.trim().toUpperCase()) {
      return;
    }
    showDialog<void>(
      context: context,
      builder: (_) =>
          PopScope(canPop: false, child: ProgressDialog(ap.loading)),
      barrierDismissible: false,
    );
    final ApiResult<UserInfo>? result;
    try {
      result = await session.refreshProfile(newEmail: newEmail);
    } finally {
      if (mounted) Navigator.pop(context);
    }
    if (!mounted) return;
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
