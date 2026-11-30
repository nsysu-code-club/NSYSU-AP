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

  FocusNode usernameFocusNode = FocusNode();
  FocusNode passwordFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    AnalyticsUtil.instance.setCurrentScreen('LoginPage', 'login_page.dart');
    _getPreference();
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
              onChanged: _onAutoLoginChanged,
            ),
            TextCheckBox(
              text: ap.rememberPassword,
              value: isRememberPassword,
              onChanged: _onRememberPasswordChanged,
            ),
          ],
        ),
        const SizedBox(height: 8.0),
        ApButton(
          text: ap.login,
          onPressed: _submitting
              ? null
              : () {
                  _login();
                  AnalyticsUtil.instance.logEvent('login_click');
                },
        ),
        ApFlatButton(
          onPressed: _submitting
              ? null
              : () async {
                  final dynamic username = await Navigator.push(
                    context,
                    MaterialPageRoute<dynamic>(
                      builder: (_) => SearchStudentIdPage(),
                    ),
                  );
                  if (username != null && username is String) {
                    setState(() {
                      _username.text = username;
                    });
                    if (!context.mounted) return;
                    UiUtil.instance.showToast(context, app.firstLoginHint);
                  }
                },
          text: ap.searchUsername,
        ),
      ],
    );
  }

  Future<void> _onRememberPasswordChanged(bool? value) async {
    if (value == null) return;
    setState(() {
      isRememberPassword = value;
      if (!value) isAutoLogin = false;
    });
    await ShareDataWidget.of(
      context,
    )!.data.loginSession.setRememberPassword(value);
  }

  Future<void> _onAutoLoginChanged(bool? value) async {
    if (value == null) return;
    setState(() {
      isAutoLogin = value;
      if (value) isRememberPassword = true;
    });
    if (!value) {
      await ShareDataWidget.of(context)!.data.loginSession.disableAutoLogin();
    }
  }

  void _getPreference() {
    isRememberPassword = PreferenceUtil.instance.getBool(
      Constants.prefRememberPassword,
      true,
    );
    isAutoLogin = PreferenceUtil.instance.getBool(
      Constants.prefAutoLogin,
      false,
    );
    final String username = PreferenceUtil.instance.getString(
      Constants.prefUsername,
      '',
    );
    final SchoolLoginSession session = context
        .getInheritedWidgetOfExactType<ShareDataWidget>()!
        .data
        .loginSession;
    final String password = session.rememberedPassword;
    setState(() {
      _username.text = username;
      _password.text = password;
    });
  }

  Future<void> _login() async {
    if (_submitting) return;
    if (_username.text.trim().isEmpty || _password.text.isEmpty) {
      UiUtil.instance.showToast(context, ap.doNotEmpty);
      return;
    }
    final MyAppState appState = ShareDataWidget.of(context)!.data;
    final NavigatorState navigator = Navigator.of(context);
    final ModalRoute<dynamic>? route = ModalRoute.of(context);
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    if (_username.text.contains(' ')) {
      AnalyticsUtil.instance.logEvent('username_has_empty');
    }
    final String username = _username.text.replaceAll(' ', '').toUpperCase();
    final ApiResult<GeneralResponse>? result;
    try {
      result = await appState.loginSession.login(
        username: username,
        password: _password.text,
        rememberPassword: isRememberPassword,
        autoLogin: isAutoLogin,
        loadProfile: appState.getUserInfo,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
    if (!navigator.mounted) return;
    switch (result) {
      case ApiSuccess<GeneralResponse>():
        if (route?.isCurrent == true) {
          navigator.pop(true);
          TextInput.finishAutofillContext();
        }
      case ApiError<GeneralResponse>(:final GeneralResponse response):
        if (response.statusCode == 400) {
          UiUtil.instance.showToast(navigator.context, ap.loginFail);
        } else if (response.statusCode == 401) {
          UiUtil.instance.showToast(navigator.context, app.pleaseConfirmForm);
          if (mounted && route?.isCurrent == true) {
            Utils.openConfirmForm(
              context,
              mounted: mounted,
              username: username,
            );
          }
        } else {
          UiUtil.instance.showToast(navigator.context, ap.unknownError);
        }
      case ApiFailure<GeneralResponse>(:final DioException exception):
        UiUtil.instance.showToast(
          navigator.context,
          exception.i18nMessage ?? ap.unknownError,
        );
      case null:
        break;
    }
  }
}
