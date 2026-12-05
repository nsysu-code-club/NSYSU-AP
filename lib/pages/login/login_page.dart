import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nsysu_ap/app.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/pages/login/search_student_id_page.dart';
import 'package:nsysu_ap/utils/app_localizations.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/utils/utils.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';

class LoginPage extends StatefulWidget {
  static const String routerName = '/login';

  @override
  LoginPageState createState() => LoginPageState();
}

class LoginPageState extends State<LoginPage> {
  final TextEditingController _username = TextEditingController();
  final TextEditingController _password = TextEditingController();

  bool isRememberPassword = true;
  bool isAutoLogin = false;
  bool _submitting = false;
  bool _savingPreference = false;
  bool _passwordWasPrefilled = false;
  late final SchoolLoginSession _session;

  bool get _controlsLocked =>
      _submitting ||
      _savingPreference ||
      _session.pendingPreferenceChange != null;

  FocusNode usernameFocusNode = FocusNode();
  FocusNode passwordFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    AnalyticsUtil.instance.setCurrentScreen('LoginPage', 'login_page.dart');
    _session = context
        .getInheritedWidgetOfExactType<ShareDataWidget>()!
        .data
        .loginSession;
    _getPreference();
    final SchoolLoginPreferenceChange? change =
        _session.pendingPreferenceChange;
    final Future<void>? write = _session.preferenceWrite;
    if (change != null && write != null) {
      unawaited(_savePreference(change, inFlight: write));
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    usernameFocusNode.dispose();
    passwordFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final SchoolLoginPreferenceChange? change =
        _session.pendingPreferenceChange;
    final String preferenceLabel =
        change == SchoolLoginPreferenceChange.disableAutoLogin
        ? ap.autoLogin
        : ap.rememberPassword;
    return LoginScaffold(
      logoSource: 'N',
      appBarTitle: ap.login,
      forms: <Widget>[
        ApTextField(
          key: const Key('username'),
          controller: _username,
          focusNode: usernameFocusNode,
          onSubmitted: (String text) {
            usernameFocusNode.unfocus();
            FocusScope.of(context).requestFocus(passwordFocusNode);
          },
          labelText: ap.studentId,
          autofillHints: const <String>[AutofillHints.username],
        ),
        const SizedBox(height: 16.0),
        ApTextField(
          key: const Key('password'),
          obscureText: true,
          textInputAction: TextInputAction.send,
          controller: _password,
          focusNode: passwordFocusNode,
          onChanged: (_) => _passwordWasPrefilled = false,
          onSubmitted: (String text) {
            passwordFocusNode.unfocus();
            _login();
          },
          labelText: ap.password,
          autofillHints: const <String>[AutofillHints.password],
        ),
        const SizedBox(height: 8.0),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          children: <Widget>[
            TextCheckBox(
              text: ap.autoLogin,
              value: isAutoLogin,
              onChanged: _controlsLocked ? null : _onAutoLoginChanged,
            ),
            TextCheckBox(
              text: ap.rememberPassword,
              value: isRememberPassword,
              onChanged: _controlsLocked ? null : _onRememberPasswordChanged,
            ),
          ],
        ),
        if (_savingPreference)
          LinearProgressIndicator(semanticsLabel: ap.loading)
        else if (change != null)
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: <Widget>[
              Text('$preferenceLabel · ${ap.somethingError}'),
              TextButton(
                onPressed: () => _savePreference(change),
                child: Text(ap.retry),
              ),
            ],
          ),
        const SizedBox(height: 8.0),
        ApButton(
          text: ap.login,
          onPressed: _controlsLocked
              ? null
              : () {
                  _login();
                  AnalyticsUtil.instance.logEvent('login_click');
                },
        ),
        ApFlatButton(
          onPressed: _controlsLocked
              ? null
              : () async {
                  final dynamic username = await Navigator.push(
                    context,
                    MaterialPageRoute<dynamic>(
                      builder: (_) => SearchStudentIdPage(),
                    ),
                  );
                  if (!context.mounted ||
                      ModalRoute.of(context)?.isCurrent != true) {
                    return;
                  }
                  if (username is String) {
                    setState(() {
                      _username.text = username;
                    });
                    UiUtil.instance.showToast(context, app.firstLoginHint);
                  }
                },
          text: ap.searchUsername,
        ),
      ],
    );
  }

  void _onRememberPasswordChanged(bool? value) {
    if (_controlsLocked || value == null) return;
    _savePreference(
      value
          ? SchoolLoginPreferenceChange.enableRememberPassword
          : SchoolLoginPreferenceChange.disableRememberPassword,
    );
  }

  void _onAutoLoginChanged(bool? value) {
    if (_controlsLocked || value == null) return;
    if (value) {
      setState(() {
        isAutoLogin = true;
        isRememberPassword = true;
      });
    } else {
      _savePreference(SchoolLoginPreferenceChange.disableAutoLogin);
    }
  }

  Future<void> _savePreference(
    SchoolLoginPreferenceChange change, {
    Future<void>? inFlight,
  }) async {
    if (_submitting || _savingPreference) return;
    if (change == SchoolLoginPreferenceChange.disableRememberPassword &&
        _passwordWasPrefilled) {
      _password.clear();
      _passwordWasPrefilled = false;
    }
    setState(() => _savingPreference = true);
    try {
      await (inFlight ??
          switch (change) {
            SchoolLoginPreferenceChange.disableAutoLogin =>
              _session.disableAutoLogin(),
            SchoolLoginPreferenceChange.disableRememberPassword =>
              _session.setRememberPassword(false),
            SchoolLoginPreferenceChange.enableRememberPassword =>
              _session.setRememberPassword(true),
          });
      if (!mounted) return;
      switch (change) {
        case SchoolLoginPreferenceChange.disableAutoLogin:
          isAutoLogin = false;
        case SchoolLoginPreferenceChange.disableRememberPassword:
          isRememberPassword = false;
          isAutoLogin = false;
        case SchoolLoginPreferenceChange.enableRememberPassword:
          isRememberPassword = true;
      }
    } catch (_) {
      // The session retains the exact change for the retry button.
    } finally {
      if (mounted) setState(() => _savingPreference = false);
    }
  }

  void _getPreference() {
    isRememberPassword = PreferenceUtil.instance.getBool(
      Constants.prefRememberPassword,
      true,
    );
    isAutoLogin =
        !_session.autoLoginRevoked &&
        PreferenceUtil.instance.getBool(Constants.prefAutoLogin, false);
    final String username = PreferenceUtil.instance.getString(
      Constants.prefUsername,
      '',
    );
    final String password = _session.rememberedPassword;
    setState(() {
      _username.text = username;
      _password.text = password;
      _passwordWasPrefilled = password.isNotEmpty;
    });
  }

  Future<void> _login() async {
    if (_controlsLocked) return;
    if (_username.text.trim().isEmpty || _password.text.isEmpty) {
      UiUtil.instance.showToast(context, ap.doNotEmpty);
      return;
    }
    final MyAppState appState = ShareDataWidget.of(context)!.data;
    final SchoolLoginSession session = appState.loginSession;
    final ModalRoute<dynamic>? route = ModalRoute.of(context);
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    if (_username.text.contains(' ')) {
      AnalyticsUtil.instance.logEvent('username_has_empty');
    }
    final String username = _username.text.replaceAll(' ', '').toUpperCase();
    final Future<ApiResult<GeneralResponse>?> login = session.login(
      username: username,
      password: _password.text,
      rememberPassword: isRememberPassword,
      autoLogin: isAutoLogin,
      loadProfile: appState.getUserInfo,
    );
    final int attempt = session.loginAttempt;
    final ApiResult<GeneralResponse>? result;
    try {
      result = await login;
    } catch (_) {
      if (mounted &&
          route?.isCurrent == true &&
          session.isCurrentAttempt(attempt)) {
        UiUtil.instance.showToast(context, ap.somethingError);
      }
      return;
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
    if (!mounted ||
        route?.isCurrent != true ||
        !session.isCurrentAttempt(attempt)) {
      return;
    }
    switch (result) {
      case ApiSuccess<GeneralResponse>():
        Navigator.of(context).pop(true);
        TextInput.finishAutofillContext();
      case ApiError<GeneralResponse>(:final GeneralResponse response):
        if (response.statusCode == 400) {
          UiUtil.instance.showToast(context, ap.loginFail);
        } else if (response.statusCode == 401) {
          UiUtil.instance.showToast(context, app.pleaseConfirmForm);
          await Utils.openConfirmForm(
            context,
            isCurrentAttempt: () => session.isCurrentAttempt(attempt),
            username: username,
          );
        } else {
          UiUtil.instance.showToast(context, ap.unknownError);
        }
      case ApiFailure<GeneralResponse>(:final DioException exception):
        UiUtil.instance.showToast(
          context,
          exception.i18nMessage ?? ap.unknownError,
        );
      case null:
        break;
    }
  }
}
