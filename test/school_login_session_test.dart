import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/app.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/pages/login/login_page.dart';
import 'package:nsysu_ap/pages/user_info_page.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

class _Preferences extends Fake implements PreferenceUtil {
  final Map<String, Object> values = <String, Object>{};
  Completer<void>? writing;
  Completer<void>? releaseWrite;

  @override
  bool getBool(String key, bool def) => values[key] as bool? ?? def;

  @override
  String getString(String key, String def) => values[key] as String? ?? def;

  @override
  String getStringSecurity(String key, String def) => getString(key, def);

  @override
  Future<void> setStringSecurity(String key, String value) async {
    if (key == Constants.prefAutoLoginProfile && writing != null) {
      writing!.complete();
      await releaseWrite!.future;
    }
    values[key] = value;
  }

  @override
  Future<void> setString(String key, String value) async => values[key] = value;

  @override
  Future<void> setBool(String key, bool value) async => values[key] = value;

  @override
  Future<bool> remove(String key) async {
    values.remove(key);
    return true;
  }
}

class _School extends Fake implements SelcrsHelper {
  final Completer<ApiResult<GeneralResponse>> loginResult =
      Completer<ApiResult<GeneralResponse>>();
  final Completer<ApiResult<UserInfo>> profileResult =
      Completer<ApiResult<UserInfo>>();
  final Completer<ApiResult<UserInfo>> emailResult =
      Completer<ApiResult<UserInfo>>();
  final Completer<void> loginStarted = Completer<void>();
  int profileCalls = 0;

  @override
  Future<ApiResult<GeneralResponse>> login({
    required String username,
    required String password,
    int errorCount = 0,
  }) {
    loginStarted.complete();
    return loginResult.future;
  }

  @override
  Future<ApiResult<UserInfo>> getUserInfo() {
    profileCalls++;
    return profileResult.future;
  }

  @override
  Future<ApiResult<UserInfo>> changeMail({required String mail}) =>
      emailResult.future;

  void accept() => loginResult.complete(
    ApiSuccess<GeneralResponse>(GeneralResponse.success()),
  );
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

UserInfo _profile(String id, String name) =>
    UserInfo(id: id, department: 'Test', name: name);

void main() {
  final _Preferences preferences = _Preferences();
  late List<_School> clients;
  late SchoolLoginSession session;
  final UserInfo cached = _profile('B1', 'Cached');
  final UserInfo fresh = _profile('B1', 'Updated');
  final UserInfo other = _profile('B2', 'Other account');

  void seed() {
    preferences.values.addAll(<String, Object>{
      Constants.prefAutoLogin: true,
      Constants.prefUsername: 'B1',
      Constants.prefPassword: 'test',
      Constants.prefAutoLoginProfile: cached.toRawJson(),
    });
  }

  Future<ApiResult<GeneralResponse>?> loginManually(
    String account, {
    bool autoLogin = false,
  }) => session.login(
    username: account,
    password: 'test',
    autoLogin: autoLogin,
    rememberPassword: autoLogin,
  );

  setUpAll(() {
    registerApCommonService();
    registerApCommonCore(preference: preferences);
  });

  void createSession() {
    clients = <_School>[];
    session = SchoolLoginSession(
      preferences,
      newClient: () {
        final _School client = _School();
        clients.add(client);
        return client;
      },
    );
  }

  setUp(() {
    preferences.values.clear();
    preferences.writing = null;
    preferences.releaseWrite = null;
    createSession();
  });
  tearDown(() => session.dispose());

  void seedWidgetSession() {
    // Initialize pending writes in the widget test's fake-async zone.
    session.dispose();
    createSession();
    seed();
  }

  test(
    'opt-in return displays matching cached data before authentication',
    () async {
      seed();
      final List<SchoolLoginProgress> phases = <SchoolLoginProgress>[];
      final Completer<void> finished = Completer<void>();
      session.addListener(() {
        if (phases.lastOrNull != session.progress) phases.add(session.progress);
        if (session.progress == SchoolLoginProgress.idle &&
            !finished.isCompleted) {
          finished.complete();
        }
      });
      final Future<ApiResult<GeneralResponse>?> login = session.restore();
      expect(session.profile, cached);
      expect(session.isAuthenticated, isFalse);
      expect(session.authenticatedClient, isNull);
      expect(session.progress, SchoolLoginProgress.authenticating);
      expect(await session.refreshProfile(), isNull);
      expect(clients.single.profileCalls, 0);
      clients.single.accept();
      await login;
      expect(session.isAuthenticated, isTrue);
      expect(session.authenticatedClient, same(clients.single));
      expect(session.progress, SchoolLoginProgress.loadingProfile);
      expect(clients.single.profileCalls, 1);
      expect(session.profile, cached);
      clients.single.profileResult.complete(ApiSuccess<UserInfo>(fresh));
      await finished.future;
      expect(phases, <SchoolLoginProgress>[
        SchoolLoginProgress.authenticating,
        SchoolLoginProgress.loadingProfile,
        SchoolLoginProgress.idle,
      ]);
      expect(session.profile, fresh);
      expect(
        preferences.values[Constants.prefAutoLoginProfile],
        fresh.toRawJson(),
      );
    },
  );

  test(
    'opt-out starts signed out and a manual login fetches fresh data',
    () async {
      seed();
      preferences.values[Constants.prefAutoLogin] = false;
      expect(await session.restore(), isNull);
      expect(clients, isEmpty);
      expect(session.profile, isNull);
      expect(session.progress, SchoolLoginProgress.idle);
      final Future<ApiResult<GeneralResponse>?> login = loginManually('B1');
      expect(session.profile, isNull);
      clients.single.accept();
      await login;
      clients.single.profileResult.complete(ApiSuccess<UserInfo>(fresh));
      await session.refreshProfile();
      expect(session.profile, fresh);
      expect(
        preferences.values,
        isNot(contains(Constants.prefAutoLoginProfile)),
      );
      expect(preferences.values, isNot(contains(Constants.prefPassword)));
      expect(preferences.getBool(Constants.prefAutoLogin, true), isFalse);
    },
  );

  test(
    'first opt-in stores a snapshot only after verified school data',
    () async {
      final Future<ApiResult<GeneralResponse>?> login = loginManually(
        'b1',
        autoLogin: true,
      );
      expect(session.profile, isNull);
      clients.single.accept();
      await login;
      expect(preferences.values[Constants.prefUsername], 'B1');
      expect(
        preferences.values,
        isNot(contains(Constants.prefAutoLoginProfile)),
      );
      clients.single.profileResult.complete(ApiSuccess<UserInfo>(fresh));
      await session.refreshProfile();
      expect(
        preferences.values[Constants.prefAutoLoginProfile],
        fresh.toRawJson(),
      );
    },
  );

  test(
    'a failed background login leaves the saved profile read-only',
    () async {
      seed();
      final Future<ApiResult<GeneralResponse>?> login = session.restore();
      clients.single.loginResult.complete(
        ApiFailure<GeneralResponse>(
          DioException(requestOptions: RequestOptions(path: '/login')),
        ),
      );
      await login;
      expect(session.isAuthenticated, isFalse);
      expect(session.progress, SchoolLoginProgress.idle);
      expect(session.profile, cached);
      expect(
        await session.refreshProfile(newEmail: 'changed@example.test'),
        isNull,
      );
      expect(
        preferences.values[Constants.prefAutoLoginProfile],
        cached.toRawJson(),
      );
    },
  );

  test(
    'a transient manual retry preserves an existing same-account opt-in',
    () async {
      seed();
      final Future<ApiResult<GeneralResponse>?> automatic = session.restore();
      clients.single.loginResult.complete(
        ApiFailure<GeneralResponse>(
          DioException(
            requestOptions: RequestOptions(path: '/login'),
            type: DioExceptionType.connectionError,
          ),
        ),
      );
      expect(await automatic, isA<ApiFailure<GeneralResponse>>());
      expect(session.profile, cached);
      final Future<ApiResult<GeneralResponse>?> retry = session.login(
        username: 'b1',
        password: 'unverified-retry',
        rememberPassword: true,
        autoLogin: true,
      );
      final _School retryClient = clients.last;
      await retryClient.loginStarted.future;
      expect(session.profile, isNull);
      expect(session.authenticatedClient, isNull);
      retryClient.loginResult.complete(
        ApiFailure<GeneralResponse>(
          DioException(
            requestOptions: RequestOptions(path: '/login'),
            type: DioExceptionType.receiveTimeout,
          ),
        ),
      );
      expect(await retry, isA<ApiFailure<GeneralResponse>>());
      expect(preferences.getBool(Constants.prefAutoLogin, false), isTrue);
      expect(session.rememberedPassword, 'test');
      expect(
        preferences.values[Constants.prefAutoLoginProfile],
        cached.toRawJson(),
      );

      session.dispose();
      createSession();
      late Future<ApiResult<UserInfo>?> refresh;
      final Future<ApiResult<GeneralResponse>?> next = session.restore(
        loadProfile: () async {
          refresh = session.refreshProfile();
          await refresh;
        },
      );
      expect(session.profile, cached);
      expect(session.isAuthenticated, isFalse);
      clients.single.accept();
      expect(await next, isA<ApiSuccess<GeneralResponse>>());
      clients.single.profileResult.complete(ApiSuccess<UserInfo>(fresh));
      expect(await refresh, isA<ApiSuccess<UserInfo>>());
      expect(session.authenticatedClient, same(clients.single));
      expect(session.progress, SchoolLoginProgress.idle);
      expect(session.profile, fresh);
      expect(
        preferences.values[Constants.prefAutoLoginProfile],
        fresh.toRawJson(),
      );
    },
  );

  test(
    'a mismatched or corrupt snapshot cannot identify the signed-in user',
    () async {
      for (final String invalid in <String>['{invalid', other.toRawJson()]) {
        seed();
        preferences.values[Constants.prefAutoLoginProfile] = invalid;
        final Future<ApiResult<GeneralResponse>?> login = session.restore();
        expect(session.profile, isNull);
        clients.last.accept();
        await login;
      }
    },
  );

  test(
    'wrong account or an empty school response cannot replace the snapshot',
    () async {
      for (final UserInfo invalid in <UserInfo>[other, UserInfo.empty()]) {
        seed();
        final Future<ApiResult<GeneralResponse>?> login = session.restore();
        clients.last.accept();
        await login;
        clients.last.profileResult.complete(ApiSuccess<UserInfo>(invalid));
        expect(await session.refreshProfile(), isA<ApiError<UserInfo>>());
        expect(session.profile, cached);
        expect(
          preferences.values[Constants.prefAutoLoginProfile],
          cached.toRawJson(),
        );
      }
    },
  );

  test(
    'rejecting a new login does not save that account or grant access',
    () async {
      seed();
      final Future<ApiResult<GeneralResponse>?> login = loginManually(
        'B2',
        autoLogin: true,
      );
      clients.single.loginResult.complete(
        const ApiError<GeneralResponse>(
          GeneralResponse(statusCode: 400, message: 'rejected'),
        ),
      );
      await login;
      expect(preferences.values[Constants.prefUsername], 'B1');
      expect(preferences.getBool(Constants.prefAutoLogin, true), isFalse);
      expect(session.profile, isNull);
      expect(session.isAuthenticated, isFalse);
    },
  );

  test(
    'old profile response cannot overwrite a successful account switch',
    () async {
      seed();
      final Future<ApiResult<GeneralResponse>?> first = session.restore();
      final _School schoolA = clients.single;
      schoolA.accept();
      await first;
      final Future<ApiResult<UserInfo>?> lateProfile = session.refreshProfile();
      final Future<ApiResult<GeneralResponse>?> second = loginManually(
        'B2',
        autoLogin: true,
      );
      expect(session.profile, isNull);
      clients.last.accept();
      await second;
      clients.last.profileResult.complete(ApiSuccess<UserInfo>(other));
      await session.refreshProfile();
      schoolA.profileResult.complete(ApiSuccess<UserInfo>(fresh));
      expect(await lateProfile, isNull);
      expect(session.profile, other);
      expect(
        preferences.values[Constants.prefAutoLoginProfile],
        other.toRawJson(),
      );
    },
  );

  test(
    'logout invalidates pending authentication and stops startup restore',
    () async {
      seed();
      final Future<ApiResult<GeneralResponse>?> login = session.restore();
      final _School old = clients.single;
      await session.logout();
      old.accept();
      expect(await login, isNull);
      expect(session.isAuthenticated, isFalse);
      expect(session.profile, isNull);
      expect(await session.restore(), isNull);
      expect(
        preferences.values,
        isNot(contains(Constants.prefAutoLoginProfile)),
      );
    },
  );

  test(
    'logout drains a profile write already in progress before clearing',
    () async {
      seed();
      final Future<ApiResult<GeneralResponse>?> login = session.restore();
      clients.single.accept();
      await login;
      preferences.writing = Completer<void>();
      preferences.releaseWrite = Completer<void>();
      clients.single.profileResult.complete(ApiSuccess<UserInfo>(fresh));
      final Future<ApiResult<UserInfo>?> refresh = session.refreshProfile();
      await preferences.writing!.future;
      final Future<void> cleared = session.logout();
      expect(session.profile, isNull);
      preferences.releaseWrite!.complete();
      expect(await refresh, isNull);
      await cleared;
      expect(
        preferences.values,
        isNot(contains(Constants.prefAutoLoginProfile)),
      );
      expect(preferences.getBool(Constants.prefAutoLogin, true), isFalse);
    },
  );

  test('turning auto login off revokes an outstanding restore', () async {
    seed();
    final Future<ApiResult<GeneralResponse>?> login = session.restore();
    final _School old = clients.single;
    await session.disableAutoLogin();
    expect(session.progress, SchoolLoginProgress.idle);
    old.accept();
    expect(await login, isNull);
    expect(session.isAuthenticated, isFalse);
    expect(session.profile, isNull);
    expect(await session.restore(), isNull);
  });
  test('an old refresh cannot end progress for a newer manual login', () async {
    seed();
    late Future<ApiResult<UserInfo>?> oldRefresh;
    final Future<ApiResult<GeneralResponse>?> automatic = session.restore(
      loadProfile: () async {
        oldRefresh = session.refreshProfile();
        await oldRefresh;
      },
    );
    final _School first = clients.single;
    first.accept();
    await automatic;
    expect(session.progress, SchoolLoginProgress.loadingProfile);
    late Future<ApiResult<UserInfo>?> newRefresh;
    final Future<ApiResult<GeneralResponse>?> manual = session.login(
      username: 'B2',
      password: 'test',
      autoLogin: true,
      rememberPassword: true,
      loadProfile: () async {
        newRefresh = session.refreshProfile();
        await newRefresh;
      },
    );
    expect(session.progress, SchoolLoginProgress.authenticating);
    expect(session.profile, isNull);
    final _School second = clients.last;
    second.accept();
    await manual;
    expect(second.profileCalls, 1);
    first.profileResult.complete(ApiSuccess<UserInfo>(fresh));
    expect(await oldRefresh, isNull);
    expect(session.progress, SchoolLoginProgress.loadingProfile);
    expect(session.authenticatedClient, same(second));
    second.profileResult.complete(
      ApiError<UserInfo>(GeneralResponse.unknownError()),
    );
    expect(await newRefresh, isA<ApiError<UserInfo>>());
    expect(session.progress, SchoolLoginProgress.idle);
    expect(session.profile, isNull);
  });

  test('a superseded refresh cannot end the current profile request', () async {
    seed();
    late Future<ApiResult<UserInfo>?> initial;
    final Future<ApiResult<GeneralResponse>?> login = session.restore(
      loadProfile: () async {
        initial = session.refreshProfile();
        await initial;
      },
    );
    final _School school = clients.single;
    school.accept();
    await login;
    final Future<ApiResult<UserInfo>?> edit = session.refreshProfile(
      newEmail: 'updated@example.test',
    );
    school.profileResult.complete(ApiSuccess<UserInfo>(cached));
    expect(await initial, isNull);
    expect(session.progress, SchoolLoginProgress.loadingProfile);
    school.emailResult.complete(ApiSuccess<UserInfo>(fresh));
    await edit;
    expect(session.progress, SchoolLoginProgress.idle);
    expect(session.profile, fresh);
  });

  test(
    'logout clears progress even if a background loader fails later',
    () async {
      seed();
      final Completer<void> oldLoader = Completer<void>();
      final Future<ApiResult<GeneralResponse>?> first = session.restore(
        loadProfile: () => oldLoader.future,
      );
      clients.single.accept();
      await first;
      await session.logout();
      expect(session.authenticatedClient, isNull);
      expect(session.progress, SchoolLoginProgress.idle);
      seed();
      final Future<ApiResult<GeneralResponse>?> second = session.restore(
        loadProfile: () => throw StateError('profile loader failed'),
      );
      oldLoader.completeError(StateError('old loader failed'));
      await Future<void>.delayed(Duration.zero);
      expect(session.progress, SchoolLoginProgress.authenticating);
      clients.last.accept();
      await second;
      expect(session.progress, SchoolLoginProgress.idle);
    },
  );

  testWidgets('profile page renders cached details without online actions', (
    WidgetTester tester,
  ) async {
    seedWidgetSession();
    final Future<ApiResult<GeneralResponse>?> authentication = session
        .restore();
    final _AppState appState = _AppState(session);
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: session,
        builder: (_, _) => ShareDataWidget(
          data: appState,
          child: TranslationProvider(
            child: const MaterialApp(home: UserInfoPage(account: 'B1')),
          ),
        ),
      ),
    );
    expect(find.text('Cached'), findsOneWidget);
    expect(find.text(ap.offlineMode), findsNothing);
    expect(find.byIcon(Icons.edit), findsNothing);
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    expect(clients.single.profileCalls, 0);
    clients.single.accept();
    await authentication;
    await tester.pump();
    expect(find.byIcon(Icons.edit), findsOneWidget);
    clients.single.profileResult.complete(ApiSuccess<UserInfo>(fresh));
    await session.refreshProfile();
    await tester.pump();
    expect(find.text('Updated'), findsOneWidget);
    await session.logout();
    await tester.pump();
    expect(find.text('Updated'), findsNothing);
    expect(find.byIcon(Icons.edit), findsNothing);
  });
  testWidgets(
    'login form restores saved choices and waits for verified login',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 932);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      seedWidgetSession();
      bool? routeResult;
      await tester.pumpWidget(
        ShareDataWidget(
          data: _AppState(session),
          child: TranslationProvider(
            child: MaterialApp(
              home: Builder(
                builder: (BuildContext context) => TextButton(
                  onPressed: () async {
                    routeResult = await Navigator.of(context).push<bool>(
                      MaterialPageRoute<bool>(builder: (_) => LoginPage()),
                    );
                  },
                  child: const Text('Sign in'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextCheckBox>(find.byType(TextCheckBox).first).value,
        isTrue,
      );
      await tester.tap(find.byType(TextCheckBox).first);
      await tester.pumpAndSettle();
      expect(
        preferences.values,
        isNot(contains(Constants.prefAutoLoginProfile)),
      );
      await tester.enterText(find.byKey(const Key('username')), 'b2');
      await tester.tap(find.byType(ApButton));
      await tester.pump();
      expect(session.isAuthenticated, isFalse);
      expect(preferences.values[Constants.prefUsername], 'B1');
      expect(clients, hasLength(1));
      clients.single.accept();
      await tester.pumpAndSettle();
      expect(routeResult, isTrue);
      expect(session.account, 'B2');
      expect(session.profile, isNull);
      expect(preferences.getBool(Constants.prefAutoLogin, true), isFalse);
    },
  );
  testWidgets('leaving a pending login preserves the next preview route', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 932);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    seedWidgetSession();
    await tester.pumpWidget(
      ShareDataWidget(
        data: _AppState(session),
        child: TranslationProvider(
          child: MaterialApp(
            routes: <String, WidgetBuilder>{
              '/login': (_) => LoginPage(),
              '/preview': (_) => const Scaffold(body: Text('Preview page')),
            },
            home: Scaffold(
              body: Builder(
                builder: (BuildContext context) => Column(
                  children: <Widget>[
                    TextButton(
                      onPressed: () => Navigator.pushNamed(context, '/login'),
                      child: const Text('Sign in'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pushNamed(context, '/preview'),
                      child: const Text('Open preview'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ApButton));
    await tester.pump();
    expect(session.progress, SchoolLoginProgress.authenticating);
    expect(session.profile, isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open preview'));
    await tester.pumpAndSettle();
    expect(find.text('Preview page'), findsOneWidget);
    final _School school = clients.single;
    school.accept();
    await tester.pumpAndSettle();
    expect(session.progress, SchoolLoginProgress.loadingProfile);
    expect(school.profileCalls, 1);
    expect(find.text('Preview page'), findsOneWidget);
    school.profileResult.complete(ApiSuccess<UserInfo>(fresh));
    await tester.pumpAndSettle();
    expect(session.profile, fresh);
    expect(session.progress, SchoolLoginProgress.idle);
    expect(find.text('Preview page'), findsOneWidget);
  });
}
