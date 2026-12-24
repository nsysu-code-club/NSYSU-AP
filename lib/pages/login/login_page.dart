import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  bool _submitting = false;
  late final SchoolLoginSession _session;

  bool _edited = false;
  late bool _authenticated;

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
    final PreferenceUtil prefs = PreferenceUtil.instance;
    _username.text = prefs.getString(Constants.prefUsername, '');
    _password.text = _session.rememberedPassword;
    _authenticated = _session.isAuthenticated;
    _session.addListener(_onSessionChanged);
  }

  bool get _isCurrent => ModalRoute.isCurrentOf(context) == true;

  void _onSessionChanged() {
    final bool signedIn = !_authenticated && _session.isAuthenticated;
    _authenticated = _session.isAuthenticated;
    if (signedIn && !_edited && !_submitting && _isCurrent) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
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
          onChanged: (_) => _edited = true,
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
          onChanged: (_) => _edited = true,
          onSubmitted: (String text) {
            passwordFocusNode.unfocus();
            _login();
          },
          labelText: ap.password,
          autofillHints: const <String>[AutofillHints.password],
        ),
        const SizedBox(height: 16),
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
          onPressed: _submitting ? null : _searchUsername,
          text: ap.searchUsername,
        ),
      ],
    );
  }

  Future<void> _searchUsername() async {
    final String? username = await Navigator.push(
      context,
      MaterialPageRoute<String>(builder: (_) => SearchStudentIdPage()),
    );
    if (!mounted || username == null || !_isCurrent) return;
    _edited = true;
    _username.text = username;
    UiUtil.instance.showToast(context, app.firstLoginHint);
  }

  Future<void> _login() async {
    if (_submitting) return;
    if (_username.text.trim().isEmpty || _password.text.isEmpty) {
      UiUtil.instance.showToast(context, ap.doNotEmpty);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    if (_username.text.contains(' ')) {
      AnalyticsUtil.instance.logEvent('username_has_empty');
    }
    final String username = _username.text;
    final Future<ApiResult<GeneralResponse>?> login = _session.login(
      username: username,
      password: _password.text,
      manualFeedbackIsActive: () => mounted && _isCurrent,
    );
    final int attempt = _session.loginAttempt;
    bool current() => _session.isCurrentAttempt(attempt) && _isCurrent;
    void toast(String message) => UiUtil.instance.showToast(context, message);
    final ApiResult<GeneralResponse>? result;
    try {
      result = await login;
    } catch (_) {
      if (mounted && current()) toast(const SchoolLoginFailure(null).message);
      return;
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
    if (!mounted || !current() || _session.needsConfirmation) return;
    switch (result) {
      case ApiSuccess<GeneralResponse>():
        Navigator.of(context).pop(true);
        TextInput.finishAutofillContext();
      case ApiError<GeneralResponse>(
        response: GeneralResponse(statusCode: 401),
      ):
        toast(app.pleaseConfirmForm);
        await Utils.openConfirmForm(
          context,
          username: SchoolLoginSession.normalizeUsername(username),
          isCurrentAttempt: () => _session.isCurrentAttempt(attempt),
        );
      case ApiFailure<GeneralResponse>() || ApiError<GeneralResponse>():
        toast(SchoolLoginFailure(result).message);
      case null:
        return;
    }
  }
}
