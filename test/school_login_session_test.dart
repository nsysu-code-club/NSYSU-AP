import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/foundation.dart' show DebugPrintCallback, debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart' show SelcrsHelper;

import 'support/fake_school.dart';

typedef _LoginFuture = Future<ApiResult<GeneralResponse>?>;

void main() {
  late FakeLoginPreferences prefs;
  late List<FakeSchool> clients;
  late SchoolLoginSession session;
  final List<ApiResult<UserInfo>> reports = <ApiResult<UserInfo>>[];
  final UserInfo cached = testProfile('B1', 'Cached');
  final UserInfo fresh = testProfile('B1');
  final UserInfo other = testProfile('B2', 'Other account');

  const String snapshot = Constants.prefAutoLoginProfile;
  final List<String> clearedOwners = <String>[];
  Future<void> Function()? beforeClear;

  void start({bool restart = false}) {
    if (restart) session.dispose();
    clients = <FakeSchool>[];
    session = SchoolLoginSession(
      prefs,
      clearAccountData: (String owner) async {
        clearedOwners.add(owner);
        await beforeClear?.call();
      },
      onProfileResult: reports.add,
      newClient: clients.create,
    );
  }

  setUp(() {
    reports.clear();
    clearedOwners.clear();
    beforeClear = null;
    prefs = FakeLoginPreferences(cached);
    start();
  });
  tearDown(() => session.dispose());

  Future<FakeSchool> accept(_LoginFuture login) async {
    final FakeSchool school = clients.last..accept();
    expect(await login, isA<ApiSuccess<GeneralResponse>>());
    return school;
  }

  Future<void> releaseWrite(
    Future<void> revoke,
    Future<Object?> pending,
  ) async {
    prefs.release.complete();
    expect(await pending, isNull);
    await revoke;
  }

  Future<void> respond(Reply<UserInfo> result, UserInfo profile) async {
    result.succeed(profile);
    await Future<void>.delayed(Duration.zero);
  }

  test('switching requires verification and successful cleanup', () async {
    beforeClear = () => Future<void>.error(StateError('cleanup unavailable'));
    final _LoginFuture failed = session.loginAs('b2');
    final FakeSchool rejected = clients.last..accept();
    await expectLater(failed, throwsStateError);
    expect(clients.last, isNot(same(rejected)));
    expect(session.isAuthenticated, isFalse);
    expect(session.account, isEmpty);
    expect(prefs.values[Constants.prefUsername], 'B1');
    expect(await session.restore(), isNull);

    beforeClear = null;
    await accept(session.loginAs('b2'));
    expect(clearedOwners, <String>['B1', 'B1']);
    expect(session.account, 'B2');
    expect(session.isAuthenticated, isTrue);
  });

  test('logout during switch clears the previous owner', () async {
    beforeClear = () {
      if (!prefs.writing.isCompleted) prefs.writing.complete();
      return prefs.release.future;
    };
    final _LoginFuture login = session.loginAs('B2');
    clients.single.accept();
    await prefs.writing.future;
    expect(session.authenticatedClient, isNull);
    final Future<void> logout = session.logout();
    expect(clearedOwners, <String>['B1']);
    await releaseWrite(logout, login);
    expect(clearedOwners, <String>['B1', 'B1']);
    expect(session.account, isEmpty);
    expect(prefs.values[Constants.prefUsername], 'B1');
  });

  test('matching credentials join automatic login', () async {
    final _LoginFuture login = session.restore();
    expect(session.loginAs(' b1 '), same(login));
    expect(session.profile, cached);
    expect(session.isAuthenticated, isFalse);
    expect(session.authenticatedClient, isNull);
    expect(session.progress, SchoolLoginProgress.authenticating);
    expect(await session.refreshProfile(), isNull);
    expect(clients.single.profileCalls, 0);
    final FakeSchool school = await accept(login);
    expect(session.authenticatedClient, same(school));
    expect(session.progress, SchoolLoginProgress.loadingProfile);
    expect(school.profileCalls, 1);
    expect(prefs.passwordWrites, 0);
    expect(session.profile, cached);
    await respond(school.profileResult, fresh);
    expect(session.progress, SchoolLoginProgress.idle);
    expect(session.profile, fresh);
    expect(prefs.values[snapshot], fresh.toRawJson());
  });

  for (final String? disabled in <String?>[
    null,
    Constants.prefAutoLogin,
    Constants.prefPassword,
  ]) {
    test(
      'manual login enables restore after ${disabled ?? 'first launch'}',
      () async {
        if (disabled == null) {
          prefs.values.clear();
        } else if (disabled == Constants.prefPassword) {
          prefs.values.remove(disabled);
        } else {
          prefs.values[disabled] = false;
        }
        expect(await session.restore(), isNull);
        expect(clients, isEmpty);
        final _LoginFuture login = session.loginAs(
          'b1',
          password: 'replacement',
        );
        expect(session.profile, isNull);
        await accept(login);
        await respond(clients.single.profileResult, fresh);
        start(restart: true);
        expect(session.rememberedPassword, 'replacement');
        final _LoginFuture restore = session.restore();
        expect(session.profile, fresh);
        await accept(restore);
      },
    );
  }

  test('a failed restore retains a read-only preview', () async {
    final _LoginFuture automatic = session.restore();
    clients.single.failLogin(DioExceptionType.connectionError);
    expect(await automatic, isA<ApiFailure<GeneralResponse>>());
    expect(session.profile, cached);
    expect(session.progress, SchoolLoginProgress.idle);
    expect(session.hasLiveProfile, isFalse);
    expect(session.authenticatedClient, isNull);
    expect(session.previewAccount, 'B1');
    expect(session.restoreFailure?.result, isA<ApiFailure<GeneralResponse>>());
    expect(session.restoreFailure?.requiresLogin, isFalse);
    expect(prefs.values[Constants.prefAutoLogin], isTrue);
    await accept(session.restore());
    expect(session.restoreFailure, isNull);
    expect(session.isAuthenticated, isTrue);
  });

  test(
    'identity retry exhaustion asks for login and retains preview',
    () async {
      final _LoginFuture automatic = session.restore();
      clients.single.reject(SelcrsHelper.identityRetriesExhausted);
      final ApiResult<GeneralResponse>? result = await automatic;
      expect(session.restoreFailure?.result, same(result));
      expect(session.restoreFailure?.requiresLogin, isTrue);
      expect(session.previewAccount, 'B1');
      expect(session.rememberedPassword, 'test');
      expect(prefs.values[Constants.prefAutoLogin], isTrue);
    },
  );

  test('rejected saved credentials revoke preview across restarts', () async {
    final Future<void> restore = session.restoreInBackground();
    expect(session.previewAccount, 'B1');
    clients.single.reject(400);
    await restore;
    expect(session.restoreFailure?.requiresLogin, isTrue);
    expect(session.previewAccount, isNull);
    expect(session.profile, isNull);
    expect(prefs.values[Constants.prefAutoLogin], isFalse);
    start(restart: true);
    await session.restoreInBackground();
    expect(session.rememberedPassword, isEmpty);
    expect(session.previewAccount, isNull);
    expect(clients, isEmpty);
    final _LoginFuture manual = session.loginAs('B1');
    expect(session.previewAccount, isNull);
    await accept(manual);
    expect(session.previewAccount, 'B1');
  });

  for (final (String account, String password, int code, bool clears)
      in <(String, String, int, bool)>[
        (' b1 ', 'test', 400, true),
        ('B1', 'wrong', 400, false),
        ('B2', 'test', 400, false),
        ('B1', 'test', SelcrsHelper.identityRetriesExhausted, false),
      ]) {
    test('manual rejection ($account, $password, $code)', () async {
      await session.logout();
      final _LoginFuture manual = session.loginAs(account, password: password);
      clients.last.reject(code);
      final ApiResult<GeneralResponse>? result = await manual;
      expect((result! as ApiError<GeneralResponse>).response.statusCode, code);
      expect(session.restoreFailure, isNull);
      expect(session.isAuthenticated, isFalse);
      start(restart: true);
      expect(session.rememberedPassword, clears ? '' : 'test');
      expect(prefs.values[Constants.prefUsername], 'B1');
      expect(await session.restore(), isNull);
    });
  }

  test(
    'manual rejection disables automatic restore for saved credentials',
    () async {
      final _LoginFuture manual = session.loginAs('B1');
      clients.last.reject(400);
      expect(await manual, isA<ApiError<GeneralResponse>>());
      expect(prefs.values, isNot(contains(Constants.prefPassword)));
      expect(prefs.values, isNot(contains(snapshot)));
      expect(prefs.values[Constants.prefAutoLogin], isFalse);
      expect(session.restoreFailure, isNull);
      start(restart: true);
      expect(await session.restore(), isNull);
      expect(clients, isEmpty);
    },
  );

  test('rejects mismatched snapshots and clears only damaged data', () async {
    prefs.values[snapshot] = other.toRawJson();
    final _LoginFuture mismatch = session.restore();
    expect(session.profile, isNull);
    await accept(mismatch);

    prefs.values[snapshot] = '{not json';
    await accept(session.restore());
    expect(prefs.values, isNot(contains(snapshot)));

    prefs.values[snapshot] = 123;
    final _LoginFuture second = session.restore();
    expect(session.profile, isNull);
    prefs.values[snapshot] = fresh.toRawJson();
    await accept(second);
    expect(prefs.values[snapshot], fresh.toRawJson());
  });

  test('a cached profile stays read-only through failure and retry', () async {
    final FakeSchool school = await accept(session.restore());
    final int attempt = session.loginAttempt;
    Future<ApiResult<UserInfo>?> edit(String account, int origin) =>
        session.changeEmail(
          newEmail: 'updated@example.test',
          account: account,
          attempt: origin,
        );
    expect(await edit('B1', attempt), isNull);
    school.profileResult.fail();
    await Future<void>.delayed(Duration.zero);
    expect(session.profile, cached);
    expect(session.hasLiveProfile, isFalse);
    expect(await edit('B1', attempt), isNull);
    school.nextProfile = Reply<UserInfo>();
    final Future<ApiResult<UserInfo>?> retry = session.refreshProfile();
    school.nextProfile!.succeed(fresh);
    await retry;
    expect(session.hasLiveProfile, isTrue);
    expect(await edit('B2', attempt), isNull);
    expect(await edit('B1', attempt - 1), isNull);
    expect(school.emailCalls, 0);
    school.emailResult.succeed(fresh);
    expect(await edit(' b1 ', attempt), isA<ApiSuccess<UserInfo>>());
    expect(school.emailCalls, 1);
  });

  test('invalid profiles cannot overwrite the snapshot', () async {
    for (final UserInfo invalid in <UserInfo>[other, UserInfo.empty()]) {
      final FakeSchool school = await accept(session.restore());
      await respond(school.profileResult, invalid);
      expect(reports.last, isA<ApiError<UserInfo>>());
      expect(school.profileCalls, 1);
      expect(session.profile, cached);
      expect(prefs.values[snapshot], cached.toRawJson());
    }
  });

  for (final (String username, String password) in <(String, String)>[
    ('B2', 'test'),
    ('B1', 'test '),
  ]) {
    test('changed credentials replace restore ($username)', () async {
      final _LoginFuture old = session.restore();
      final FakeSchool original = clients.single;
      final _LoginFuture retry = session.loginAs(username, password: password);
      expect(clients, hasLength(2));
      original.accept();
      expect(await old, isNull);
      expect(original.profileCalls, 0);
      if (username == 'B1') {
        clients.last.failLogin(DioExceptionType.receiveTimeout);
        expect(await retry, isA<ApiFailure<GeneralResponse>>());
      } else {
        clients.last.reject(400);
        expect(await retry, isA<ApiError<GeneralResponse>>());
      }
      expect(clearedOwners, isEmpty);
      expect(session.isAuthenticated, isFalse);
      expect(prefs.values[Constants.prefUsername], 'B1');
      expect(session.rememberedPassword, 'test');
      expect(prefs.values[Constants.prefAutoLogin], isTrue);
      expect(prefs.values[snapshot], cached.toRawJson());
    });
  }

  test('logout blocks restore immediately but preserves prefill', () async {
    final _LoginFuture original = session.restore();
    final FakeSchool first = clients.single;
    final int oldAttempt = session.loginAttempt;
    final Future<void> cleared = session.logout();
    expect(session.rememberedPassword, 'test');
    expect(session.isCurrentAttempt(oldAttempt), isFalse);
    expect(prefs.getBool(Constants.prefAutoLogin, false), isTrue);
    final _LoginFuture raced = session.restore();
    expect(session.profile, isNull);
    first.accept();
    expect(await raced, isNull);
    expect(await original, isNull);
    await cleared;
    expect(await session.restore(), isNull);
    expect(session.progress, SchoolLoginProgress.idle);
    expect(prefs.values, isNot(contains(snapshot)));
    expect(session.authenticatedClient, isNull);
    await accept(session.loginAs('B1'));
    await accept(session.restore());
  });

  test('failed cleanup blocks restore until retry', () async {
    prefs.rejectSnapshotRemoval = true;
    final List<String> logs = <String>[];
    final DebugPrintCallback previous = debugPrint;
    debugPrint = (String? text, {int? wrapWidth}) => logs.add(text ?? '');
    addTearDown(() => debugPrint = previous);
    await expectLater(session.logout(), throwsStateError);
    expect(clearedOwners, <String>['B1']);
    expect(logs.any((String line) => line.contains('StateError')), isTrue);
    expect(logs.join(), isNot(contains('synthetic-private-value')));
    expect(await session.restore(), isNull);
    expect(session.rememberedPassword, 'test');
    prefs.rejectSnapshotRemoval = false;
    await session.retryLogoutCleanup();
    expect(prefs.values, isNot(contains(snapshot)));
  });

  test('failed sign-in leaves logout cleanup retryable', () async {
    beforeClear = () => Future<void>.error(StateError('cleanup unavailable'));
    await expectLater(session.logout(), throwsStateError);

    final _LoginFuture signIn = session.loginAs('B1');
    clients.last.failLogin(DioExceptionType.connectionError);
    expect(await signIn, isA<ApiFailure<GeneralResponse>>());
    expect(session.hasPendingLogoutCleanup, isTrue);
    await expectLater(session.retryLogoutCleanup(), throwsStateError);
    expect(session.hasPendingLogoutCleanup, isTrue);

    beforeClear = null;
    final int attempt = session.loginAttempt;
    await session.retryLogoutCleanup();
    expect(session.hasPendingLogoutCleanup, isFalse);
    expect(session.loginAttempt, attempt);
  });

  for (final String account in <String>['B1', 'B2']) {
    test('late logout retry leaves the new $account session intact', () async {
      beforeClear = () => Future<void>.error(StateError('cleanup unavailable'));
      await expectLater(session.logout(), throwsStateError);
      beforeClear = null;

      final FakeSchool client = await accept(session.loginAs(account));
      final int attempt = session.loginAttempt;
      expect(session.hasPendingLogoutCleanup, isFalse);
      expect(clearedOwners, <String>['B1', 'B1']);

      await session.retryLogoutCleanup();
      expect(session.authenticatedClient, same(client));
      expect(session.loginAttempt, attempt);
      expect(prefs.values[Constants.prefAutoLogin], isTrue);
      expect(clearedOwners, <String>['B1', 'B1']);
    });
  }

  for (final String account in <String>['B1', 'B2']) {
    test('logout stops an in-flight credential write for $account', () async {
      prefs.pauseKey = Constants.prefUsername;
      final _LoginFuture login = session.loginAs(account, password: 'new');
      clients.single.accept();
      await prefs.writing.future;
      await releaseWrite(session.logout(), login);
      expect(session.authenticatedClient, isNull);
      expect(prefs.passwordWrites, 0);
      start(restart: true);
      expect(prefs.values[Constants.prefUsername], account);
      // A new account must never be paired with the previous password.
      expect(session.rememberedPassword, account == 'B1' ? 'test' : '');
      expect(await session.restore(), isNull);
    });
  }

  test('logout waits for a pending profile write', () async {
    await accept(session.restore());
    prefs.pauseKey = snapshot;
    clients.single.profileResult.succeed(fresh);
    final Future<ApiResult<UserInfo>?> refresh = session.refreshProfile();
    await prefs.writing.future;
    final Future<void> cleared = session.logout();
    expect(session.profile, isNull);
    await releaseWrite(cleared, refresh);
    expect(prefs.values, isNot(contains(snapshot)));
    expect(prefs.getBool(Constants.prefAutoLogin, true), isFalse);
  });

  for (final bool switchAccount in <bool>[true, false]) {
    final String action = switchAccount ? 'account switch' : 'retry';
    test('a late profile cannot override a newer $action', () async {
      final FakeSchool old = await accept(session.restore());
      final Reply<UserInfo> latest;
      final UserInfo expected = switchAccount ? other : fresh;
      if (switchAccount) {
        final _LoginFuture manual = session.loginAs('B2');
        expect(session.progress, SchoolLoginProgress.authenticating);
        latest = (await accept(manual)).profileResult;
      } else {
        latest = old.nextProfile = Reply<UserInfo>();
        unawaited(session.refreshProfile());
      }
      await respond(old.profileResult, fresh);
      expect(session.progress, SchoolLoginProgress.loadingProfile);
      expect(session.profile, switchAccount ? null : cached);
      await respond(latest, expected);
      expect(session.profile, expected);
      expect((reports.single as ApiSuccess<UserInfo>).data, expected);
      expect(prefs.values[snapshot], expected.toRawJson());
      expect(session.progress, SchoolLoginProgress.idle);
    });
  }
}
