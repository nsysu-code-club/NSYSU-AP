import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/app.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/pages/user_info_page.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

class _Preferences extends Fake implements PreferenceUtil {
  @override
  bool getBool(String key, bool fallback) => true;
  @override
  String getString(String key, String fallback) => 'QA01';
  @override
  String getStringSecurity(String key, String fallback) =>
      key == Constants.prefPassword ? 'synthetic' : fallback;
  @override
  Future<void> setStringSecurity(String key, String value) async {}
}

class _School extends Fake implements SelcrsHelper {
  int logins = 0;
  int profileRequests = 0;
  final Completer<ApiResult<UserInfo>> first = Completer<ApiResult<UserInfo>>();
  final Completer<ApiResult<UserInfo>> retry = Completer<ApiResult<UserInfo>>();

  @override
  Future<ApiResult<GeneralResponse>> login({
    required String username,
    required String password,
    int errorCount = 0,
  }) async {
    logins++;
    return ApiSuccess<GeneralResponse>(GeneralResponse.success());
  }

  @override
  Future<ApiResult<UserInfo>> getUserInfo() {
    if (++profileRequests == 1) return first.future;
    return retry.future;
  }
}

class _AppState extends Fake implements MyAppState {
  _AppState(this.loginSession);
  @override
  final SchoolLoginSession loginSession;
  @override
  Future<void> getUserInfo() async {
    await loginSession.refreshProfile();
  }

  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) =>
      'TestAppState';
}

void main() {
  setUpAll(registerApCommonService);

  testWidgets('current account can retry a failed first profile request', (
    WidgetTester tester,
  ) async {
    final _School school = _School();
    final SchoolLoginSession session = SchoolLoginSession(
      _Preferences(),
      adoptLegacyCourses: (_) async {},
      newClient: () => school,
    );
    addTearDown(session.dispose);
    await session.restore();
    final _AppState app = _AppState(session);
    Future<void> showProfile(String account) => tester.pumpWidget(
      ListenableBuilder(
        listenable: session,
        builder: (_, _) => ShareDataWidget(
          data: app,
          child: TranslationProvider(
            child: MaterialApp(home: UserInfoPage(account: account)),
          ),
        ),
      ),
    );

    await showProfile('OTHER');
    expect(find.text(ap.notLogin), findsOneWidget);
    expect(find.text(ap.retry), findsNothing);

    await showProfile('QA01');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(ap.retry), findsNothing);
    school.first.complete(
      ApiFailure<UserInfo>(
        DioException.connectionError(
          requestOptions: RequestOptions(path: '/profile'),
          reason: 'synthetic connection failure',
        ),
      ),
    );
    await tester.pump();
    expect(session.isAuthenticated, isTrue);
    expect(session.profile, isNull);
    expect(find.text(ap.noData), findsOneWidget);
    final Finder retry = find.text(ap.retry);
    await tester.tap(retry);
    await tester.tap(retry);
    await tester.pump();
    expect(school.profileRequests, 2);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    school.retry.complete(
      const ApiSuccess<UserInfo>(
        UserInfo(id: 'QA01', name: 'Recovered profile', department: null),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Recovered profile'), findsOneWidget);
    expect(find.text(ap.retry), findsNothing);
    expect(school.logins, 1);
  });
}
