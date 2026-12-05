import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/foundation.dart' show DebugPrintCallback;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/app.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/pages/login/login_page.dart';
import 'package:nsysu_ap/pages/user_info_page.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

class _Preferences extends Fake implements PreferenceUtil {
  final Map<String, Object> values = <String, Object>{};
  Completer<void>? writing;
  Completer<void>? releaseWrite;
  bool failSnapshotRemoval = false;
  String? failedCourseWrite;
  Completer<void>? savingAccount;
  Completer<void>? releaseAccount;
  int passwordWrites = 0;

  @override
  bool getBool(String key, bool def) => values[key] as bool? ?? def;

  @override
  String getString(String key, String def) => values[key] as String? ?? def;

  @override
  String getStringSecurity(String key, String def) => getString(key, def);

  @override
  Future<void> setStringSecurity(String key, String value) async {
    if (key == Constants.prefPassword) passwordWrites++;
    if (key == Constants.prefAutoLoginProfile && writing != null) {
      writing!.complete();
      await releaseWrite!.future;
    }
    values[key] = value;
  }

  @override
  Future<void> setString(String key, String value) async {
    if (key == failedCourseWrite) throw StateError('synthetic storage failure');
    if (key == Constants.prefUsername && savingAccount != null) {
      savingAccount!.complete();
      await releaseAccount!.future;
    }
    values[key] = value;
  }

  @override
  Set<String> getKeys() => values.keys.toSet();

  @override
  Future<void> setBool(String key, bool value) async => values[key] = value;

  @override
  Future<bool> remove(String key) async {
    if (failSnapshotRemoval && key == Constants.prefAutoLoginProfile) {
      throw StateError('synthetic-private-value');
    }
    return values.remove(key) != null;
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
  Completer<ApiResult<UserInfo>>? nextProfile;
  int profileCalls = 0;
  int emailCalls = 0;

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
    return (profileCalls > 1 ? nextProfile : null)?.future ??
        profileResult.future;
  }

  @override
  Future<ApiResult<UserInfo>> changeMail({required String mail}) {
    emailCalls++;
    return emailResult.future;
  }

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

  void createSession({Future<void> Function(String)? adoptLegacyCourses}) {
    clients = <_School>[];
    session = SchoolLoginSession(
      preferences,
      adoptLegacyCourses: adoptLegacyCourses ?? (_) async {},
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
    preferences.failSnapshotRemoval = false;
    preferences.failedCourseWrite = null;
    preferences.savingAccount = null;
    preferences.releaseAccount = null;
    preferences.passwordWrites = 0;
    createSession();
  });
  tearDown(() => session.dispose());

  void seedWidgetSession() {
    // Initialize pending writes in the widget test's fake-async zone.
    session.dispose();
    createSession();
    seed();
  }

  group('legacy timetable adoption on verified login', () {
    const String semester = '1151';
    const Course legacyCourse = Course(
      code: 'custom_existing',
      title: 'Existing course',
      instructors: <String>[],
      times: <SectionTime>[SectionTime(weekday: 1, index: 0)],
    );
    late List<String> attempts;
    Completer<void>? firstMigrationFinished;
    Completer<void>? releaseFirstLogin;

    List<Course> coursesFor(String account) => CustomCourseData.load(
      AccountCourseCache.tag(account, semester),
    ).courses;

    Future<ApiResult<GeneralResponse>?> acceptManual(String account) {
      final Future<ApiResult<GeneralResponse>?> result = loginManually(account);
      clients.last.accept();
      return result;
    }

    setUp(() {
      attempts = <String>[];
      firstMigrationFinished = null;
      releaseFirstLogin = null;
      seed();
      CustomCourseData(courses: <Course>[legacyCourse]).save(semester);
      session.dispose();
      createSession(
        adoptLegacyCourses: (String account) async {
          attempts.add(account);
          await AccountCourseCache.adoptLegacy(account);
          if (account == 'B1' && firstMigrationFinished != null) {
            firstMigrationFinished!.complete();
            await releaseFirstLogin!.future;
          }
        },
      );
    });

    test(
      'preview and rejection preserve data for the first verified owner',
      () async {
        final Future<ApiResult<GeneralResponse>?> failed = session.restore();
        expect(session.profile, cached);
        expect(attempts, isEmpty);
        clients.single.loginResult.complete(
          ApiError<GeneralResponse>(GeneralResponse.unknownError()),
        );
        await failed;
        expect(attempts, isEmpty);
        expect(CustomCourseData.load(semester).courses, <Course>[legacyCourse]);

        List<Course>? visibleAtSignIn;
        session.addListener(() {
          if (session.isAuthenticated && session.account == 'B1') {
            visibleAtSignIn ??= coursesFor('B1');
          }
        });
        final Future<ApiResult<GeneralResponse>?> verified = session.restore();
        clients.last.accept();
        expect(await verified, isA<ApiSuccess<GeneralResponse>>());
        expect(visibleAtSignIn, <Course>[legacyCourse]);
        await session.logout();
        await acceptManual('B2');
        expect(coursesFor('B2'), isEmpty);
        expect(coursesFor('B1'), <Course>[legacyCourse]);
        expect(attempts, <String>['B1', 'B2']);
      },
    );

    test(
      'a retired school response cannot claim the new account data',
      () async {
        final Future<ApiResult<GeneralResponse>?> old = session.restore();
        final _School first = clients.single;
        await session.logout();
        await acceptManual('B2');
        first.accept();
        expect(await old, isNull);
        expect(attempts, <String>['B2']);
        expect(coursesFor('B1'), isEmpty);
        expect(coursesFor('B2'), <Course>[legacyCourse]);
        expect(session.account, 'B2');
      },
    );

    test(
      'an old migration completion cannot publish a retired session',
      () async {
        firstMigrationFinished = Completer<void>();
        releaseFirstLogin = Completer<void>();
        final Future<ApiResult<GeneralResponse>?> old = session.restore();
        final _School first = clients.single;
        first.accept();
        await firstMigrationFinished!.future;
        expect(session.authenticatedClient, isNull);
        await session.logout();
        await acceptManual('B2');
        releaseFirstLogin!.complete();
        expect(await old, isNull);
        expect(first.profileCalls, 0);
        expect(session.authenticatedClient, same(clients.last));
        expect(coursesFor('B2'), isEmpty);
        expect(coursesFor('B1'), <Course>[legacyCourse]);
      },
    );

    test('storage failure allows login and only its owner can retry', () async {
      final String destination = AccountCourseCache.tag('B1', semester);
      preferences.failedCourseWrite =
          '${ApConstants.packageName}.custom_course_data_$destination';
      expect(await acceptManual('B1'), isA<ApiSuccess<GeneralResponse>>());
      expect(session.isAuthenticated, isTrue);
      expect(CustomCourseData.load(semester).courses, <Course>[legacyCourse]);
      expect(coursesFor('B1'), isEmpty);
      await session.logout();
      preferences.failedCourseWrite = null;
      await acceptManual('B2');
      expect(coursesFor('B2'), isEmpty);
      await session.logout();
      await acceptManual('b1');
      expect(coursesFor('B1'), <Course>[legacyCourse]);
      expect(attempts, <String>['B1', 'B2', 'B1']);
    });
  });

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
        await session.changeEmail(
          newEmail: 'changed@example.test',
          account: 'B1',
          attempt: session.loginAttempt,
        ),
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

  test('removes malformed snapshots but preserves a newer valid one', () async {
    seed();
    preferences.values[Constants.prefAutoLoginProfile] = '{not json';
    final Future<ApiResult<GeneralResponse>?> first = session.restore();
    clients.last.accept();
    await first;
    expect(preferences.values, isNot(contains(Constants.prefAutoLoginProfile)));

    preferences.values[Constants.prefAutoLoginProfile] = 123;
    final Future<ApiResult<GeneralResponse>?> second = session.restore();
    expect(session.profile, isNull);
    preferences.values[Constants.prefAutoLoginProfile] = fresh.toRawJson();
    clients.last.accept();
    await second;
    expect(
      preferences.values[Constants.prefAutoLoginProfile],
      fresh.toRawJson(),
    );
  });

  test('a cached profile stays read-only through failure and retry', () async {
    seed();
    late Future<ApiResult<UserInfo>?> initial;
    final Future<ApiResult<GeneralResponse>?> login = session.restore(
      loadProfile: () async {
        initial = session.refreshProfile();
        await initial;
      },
    );
    final int attempt = session.loginAttempt;
    final _School school = clients.single;
    school.accept();
    await login;
    Future<ApiResult<UserInfo>?> edit(String account, int origin) =>
        session.changeEmail(
          newEmail: 'updated@example.test',
          account: account,
          attempt: origin,
        );
    expect(await edit('B1', attempt), isNull);
    school.profileResult.complete(
      ApiError<UserInfo>(GeneralResponse.unknownError()),
    );
    await initial;
    expect(session.profile, cached);
    expect(session.hasLiveProfile, isFalse);
    expect(await edit('B1', attempt), isNull);
    school.nextProfile = Completer<ApiResult<UserInfo>>();
    final Future<ApiResult<UserInfo>?> retry = session.refreshProfile();
    school.nextProfile!.complete(ApiSuccess<UserInfo>(fresh));
    await retry;
    expect(session.hasLiveProfile, isTrue);
    expect(await edit('B2', attempt), isNull);
    expect(await edit('B1', attempt - 1), isNull);
    expect(school.emailCalls, 0);
    school.emailResult.complete(ApiSuccess<UserInfo>(fresh));
    expect(await edit(' b1 ', attempt), isA<ApiSuccess<UserInfo>>());
    expect(school.emailCalls, 1);
  });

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

  for (final bool signOut in <bool>[true, false]) {
    final String action = signOut ? 'logout' : 'disable auto-login';
    test('$action blocks restore before queued cleanup has run', () async {
      seed();
      final Future<ApiResult<GeneralResponse>?> original = session.restore();
      final _School first = clients.single;
      final int oldAttempt = session.loginAttempt;
      final Future<void> cleared = signOut
          ? session.logout()
          : session.disableAutoLogin();
      final int clientCount = clients.length;
      expect(session.isCurrentAttempt(oldAttempt), isFalse);
      expect(preferences.getBool(Constants.prefAutoLogin, false), isTrue);
      final Future<ApiResult<GeneralResponse>?> raced = session.restore();
      expect(session.profile, isNull);
      expect(clients, hasLength(clientCount));
      first.accept();
      expect(await raced, isNull);
      expect(await original, isNull);
      await cleared;
      expect(session.authenticatedClient, isNull);
      expect(session.hasLiveProfile, isFalse);

      final Future<ApiResult<GeneralResponse>?> optIn = loginManually(
        'B1',
        autoLogin: true,
      );
      clients.last.accept();
      await optIn;
      final Future<ApiResult<GeneralResponse>?> next = session.restore();
      clients.last.accept();
      expect(await next, isA<ApiSuccess<GeneralResponse>>());
    });
  }

  test(
    'a failed cleanup keeps restore revoked and the write queue usable',
    () async {
      seed();
      preferences.failSnapshotRemoval = true;
      final List<String> logs = <String>[];
      final DebugPrintCallback previous = debugPrint;
      debugPrint = (String? text, {int? wrapWidth}) => logs.add(text ?? '');
      try {
        await expectLater(session.logout(), throwsStateError);
        expect(logs.any((String line) => line.contains('StateError')), isTrue);
        expect(logs.join(), isNot(contains('synthetic-private-value')));
        expect(await session.restore(), isNull);
        preferences.failSnapshotRemoval = false;
        await session.logout();
        expect(
          preferences.values,
          isNot(contains(Constants.prefAutoLoginProfile)),
        );
      } finally {
        debugPrint = previous;
      }
    },
  );

  test('opting out stops obsolete credential writes', () async {
    seed();
    preferences.savingAccount = Completer<void>();
    preferences.releaseAccount = Completer<void>();
    final Future<ApiResult<GeneralResponse>?> login = loginManually(
      'B1',
      autoLogin: true,
    );
    clients.single.accept();
    await preferences.savingAccount!.future;
    final Future<void> disabled = session.setRememberPassword(false);
    preferences.releaseAccount!.complete();
    expect(await login, isNull);
    await disabled;
    expect(preferences.passwordWrites, 0);
    expect(preferences.values, isNot(contains(Constants.prefPassword)));
    expect(preferences.values[Constants.prefRememberPassword], isFalse);
    expect(preferences.values[Constants.prefAutoLogin], isFalse);
    expect(session.authenticatedClient, isNull);
  });

  test(
    'a superseded account write cannot pair a new user with an old password',
    () async {
      seed();
      preferences.savingAccount = Completer<void>();
      preferences.releaseAccount = Completer<void>();
      final Future<ApiResult<GeneralResponse>?> login = session.login(
        username: 'B2',
        password: 'other password',
        autoLogin: true,
        rememberPassword: true,
      );
      clients.single.accept();
      await preferences.savingAccount!.future;
      expect(session.rememberedPassword, isEmpty);
      final Future<void> logout = session.logout();
      preferences.releaseAccount!.complete();
      expect(await login, isNull);
      await logout;

      session.dispose();
      createSession();
      expect(preferences.getString(Constants.prefUsername, ''), 'B2');
      expect(session.rememberedPassword, isEmpty);
      expect(preferences.passwordWrites, 0);
      expect(await session.restore(), isNull);
    },
  );

  test('a redundant logout succeeds with an absent snapshot', () async {
    await session.logout();
    await session.logout();
    expect(await session.restore(), isNull);
  });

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
    school.nextProfile = Completer<ApiResult<UserInfo>>();
    final Future<ApiResult<UserInfo>?> replacement = session.refreshProfile();
    school.profileResult.complete(ApiSuccess<UserInfo>(cached));
    expect(await initial, isNull);
    expect(session.progress, SchoolLoginProgress.loadingProfile);
    school.nextProfile!.complete(ApiSuccess<UserInfo>(fresh));
    await replacement;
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
      final Future<ApiResult<GeneralResponse>?> second = session.login(
        username: 'B1',
        password: 'test',
        rememberPassword: true,
        autoLogin: true,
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
    expect(find.byIcon(Icons.edit), findsNothing);
    clients.single.profileResult.complete(ApiSuccess<UserInfo>(fresh));
    await session.refreshProfile();
    await tester.pump();
    expect(find.text('Updated'), findsOneWidget);
    expect(find.byIcon(Icons.edit), findsOneWidget);
    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    final Future<ApiResult<GeneralResponse>?> replacement = session.restore();
    final _School next = clients.last;
    next.accept();
    await replacement;
    next.profileResult.complete(ApiSuccess<UserInfo>(fresh));
    await tester.pump();
    expect(session.hasLiveProfile, isTrue);
    await tester.tap(find.text(ap.confirm));
    await tester.pumpAndSettle();
    expect(next.emailCalls, 0);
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
