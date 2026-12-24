import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/app.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

UserInfo testProfile(String id, [String name = 'Updated']) =>
    UserInfo(id: id, department: 'Test', name: name);

class FakeLoginPreferences extends Fake implements PreferenceUtil {
  final Map<String, Object> values = <String, Object>{};
  FakeLoginPreferences([UserInfo? profile]) {
    resetSaved(profile);
  }

  void resetSaved([UserInfo? profile]) {
    rejectSnapshotRemoval = false;
    rejectedKey = null;
    values.clear();
    values.addAll(<String, Object>{
      Constants.prefUsername: 'B1',
      Constants.prefPassword: 'test',
      Constants.prefAutoLogin: true,
      if (profile != null) Constants.prefAutoLoginProfile: profile.toRawJson(),
    });
  }

  String? rejectedKey;
  String? pauseKey;
  final Completer<void> writing = Completer<void>();
  final Completer<void> release = Completer<void>();
  bool rejectSnapshotRemoval = false;
  int passwordWrites = 0;

  @override
  bool getBool(String key, bool def) => values[key] as bool? ?? def;

  @override
  List<String> getStringList(String key, List<String> def) =>
      values[key] as List<String>? ?? def;

  @override
  String getString(String key, String def) => values[key] as String? ?? def;

  @override
  String getStringSecurity(String key, String def) => getString(key, def);

  @override
  Future<void> setStringSecurity(String key, String value) =>
      setString(key, value);

  @override
  Future<void> setString(String key, String value) async {
    if (key == Constants.prefPassword) passwordWrites++;
    if (key == pauseKey) {
      writing.complete();
      await release.future;
    }
    values[key] = value;
  }

  @override
  Set<String> getKeys() => values.keys.toSet();

  @override
  Future<void> setBool(String key, bool value) async => values[key] = value;

  @override
  Future<bool> remove(String key) async {
    if (key == Constants.prefAutoLoginProfile) {
      if (rejectSnapshotRemoval) throw StateError('synthetic-private-value');
    }
    return key != rejectedKey && values.remove(key) != null;
  }
}

typedef Reply<T> = Completer<ApiResult<T>>;

extension FakeResponse<T> on Reply<T> {
  void succeed(T data) => complete(ApiSuccess<T>(data));
  void fail() => complete(ApiError<T>(GeneralResponse.unknownError()));
}

extension TestLogin on SchoolLoginSession {
  Future<ApiResult<GeneralResponse>?> loginAs(
    String account, {
    String password = 'test',
  }) => login(username: account, password: password);
}

extension FakeClients on List<FakeSchool> {
  FakeSchool create() {
    add(FakeSchool());
    return last;
  }
}

class FakeSchool extends Fake implements SelcrsHelper {
  final Reply<GeneralResponse> loginResult = Reply<GeneralResponse>();
  final Reply<UserInfo> profileResult = Reply<UserInfo>();
  final Reply<UserInfo> emailResult = Reply<UserInfo>();
  Reply<UserInfo>? nextProfile;
  int profileCalls = 0;
  int emailCalls = 0;

  @override
  Future<ApiResult<GeneralResponse>> login({
    required String username,
    required String password,
    int errorCount = 0,
  }) => loginResult.future;

  @override
  Future<ApiResult<UserInfo>> getUserInfo() {
    profileCalls++;
    return (profileCalls > 1 ? nextProfile : null)?.future ??
        profileResult.future;
  }

  @override
  Future<ApiResult<UserInfo>> changeMail({required String mail}) {
    emailCalls++;
    return emailResult.future;
  }

  void failLogin(DioExceptionType type) {
    final DioException failure = DioException(
      requestOptions: RequestOptions(path: '/login'),
      type: type,
    );
    loginResult.complete(ApiFailure<GeneralResponse>(failure));
  }

  void reject(int code) => loginResult.complete(
    ApiError<GeneralResponse>(GeneralResponse(statusCode: code, message: '')),
  );

  void accept() => loginResult.succeed(GeneralResponse.success());
}

class FakeLoginAppState extends Fake implements MyAppState {
  FakeLoginAppState(this.loginSession);

  @override
  final SchoolLoginSession loginSession;

  @override
  bool get isLogin => loginSession.isAuthenticated;
  @override
  UserInfo? get userInfo => loginSession.profile;

  Widget wrap(Widget child) => ListenableBuilder(
    listenable: loginSession,
    builder: (_, _) => ShareDataWidget(
      data: this,
      child: TranslationProvider(child: child),
    ),
  );

  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) =>
      'TestAppState';
}
