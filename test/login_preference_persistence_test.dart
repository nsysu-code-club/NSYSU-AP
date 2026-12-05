import 'package:ap_common/ap_common.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

class _School extends Fake implements SelcrsHelper {
  @override
  Future<ApiResult<GeneralResponse>> login({
    required String username,
    required String password,
    int errorCount = 0,
  }) async => ApiSuccess<GeneralResponse>(GeneralResponse.success());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel storage = MethodChannel(
    'plugins.flutter.io/shared_preferences',
  );
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final ApPreferenceUtil preferences = ApPreferenceUtil();
  late Map<String, Object> disk;
  late SchoolLoginSession session;
  final Set<String> refused = <String>{};
  String? refusedMethod;
  late bool sawOptimisticChange;

  SchoolLoginSession newSession({SelcrsHelper Function()? newClient}) =>
      SchoolLoginSession(
        preferences,
        adoptLegacyCourses: (_) async {},
        newClient: newClient ?? () => fail('Unexpected school request'),
      );

  setUp(() async {
    refused.clear();
    refusedMethod = null;
    sawOptimisticChange = false;
    disk = <String, Object>{
      Constants.prefAutoLogin: true,
      Constants.prefRememberPassword: true,
      Constants.prefUsername: 'TEST',
      Constants.prefAutoLoginProfile: 'saved snapshot',
    };
    messenger.setMockMethodCallHandler(storage, (MethodCall call) async {
      if (call.method == 'getAll') {
        return <String, Object>{
          for (final MapEntry<String, Object> entry in disk.entries)
            'flutter.${entry.key}': entry.value,
        };
      }
      final Map<Object?, Object?> args =
          call.arguments as Map<Object?, Object?>;
      final String key = (args['key']! as String).substring('flutter.'.length);
      final bool reject =
          refused.contains(key) &&
          (refusedMethod == null || refusedMethod == call.method);
      switch (call.method) {
        case 'setString':
        case 'setBool':
          final Object value = args['value']!;
          if (reject) {
            sawOptimisticChange = ApPreferenceUtil.prefs!.get(key) == value;
            return false;
          }
          disk[key] = value;
          return true;
        case 'remove':
          if (reject) {
            sawOptimisticChange = !preferences.getKeys().contains(key);
            return false;
          }
          return disk.remove(key) != null;
        default:
          fail('Unexpected preferences operation: ${call.method}');
      }
    });
    await preferences.init(
      key: encrypt.Key.fromLength(32),
      iv: encrypt.IV.fromLength(16),
    );
    disk[Constants.prefPassword] = ApPreferenceUtil.encrypter
        .encrypt('test password', iv: ApPreferenceUtil.iv)
        .base64;
    await ApPreferenceUtil.prefs!.reload();
    session = newSession();
  });

  tearDown(() {
    session.dispose();
    messenger.setMockMethodCallHandler(storage, null);
  });

  for (final (String action, String key) in <(String, String)>[
    ('logout', Constants.prefAutoLogin),
    ('logout', Constants.prefAutoLoginProfile),
    ('disable auto-login', Constants.prefAutoLogin),
    ('forget password', Constants.prefPassword),
    ('forget password', Constants.prefRememberPassword),
  ]) {
    test(
      '$action reports a rejected $key change and retries from disk',
      () async {
        Future<void> revoke() => switch (action) {
          'logout' => session.logout(),
          'disable auto-login' => session.disableAutoLogin(),
          _ => session.setRememberPassword(false),
        };

        final Object original = disk[key]!;
        final bool forget = action == 'forget password';
        refused.add(key);
        final Future<void> saving = revoke();
        expect(session.autoLoginRevoked, isTrue);
        if (action != 'logout') expect(session.preferenceWrite, same(saving));
        await expectLater(saving, throwsStateError);
        expect(sawOptimisticChange, isTrue);
        expect(disk[key], original);
        expect(ApPreferenceUtil.prefs!.get(key), original);
        expect(await session.restore(), isNull);
        expect(session.preferenceWrite, isNull);
        expect(session.pendingPreferenceChange, switch (action) {
          'logout' => null,
          'disable auto-login' => SchoolLoginPreferenceChange.disableAutoLogin,
          _ => SchoolLoginPreferenceChange.disableRememberPassword,
        });
        if (forget) expect(session.rememberedPassword, isEmpty);

        refused.clear();
        await revoke();
        expect(session.pendingPreferenceChange, isNull);
        // Removing an absent key returns false on this platform.
        await revoke();
        await ApPreferenceUtil.prefs!.reload();
        expect(disk[Constants.prefAutoLogin], isFalse);
        expect(disk, isNot(contains(Constants.prefAutoLoginProfile)));
        expect(disk.containsKey(Constants.prefPassword), !forget);
        expect(disk[Constants.prefRememberPassword], !forget);
        final SchoolLoginSession restarted = newSession();
        addTearDown(restarted.dispose);
        expect(await restarted.restore(), isNull);
      },
    );
  }

  test('a failed forget hides a password still present on disk', () async {
    refused.addAll(<String>{
      Constants.prefAutoLogin,
      Constants.prefRememberPassword,
      Constants.prefPassword,
    });
    await expectLater(session.setRememberPassword(false), throwsStateError);
    expect(preferences.getBool(Constants.prefRememberPassword, false), isTrue);
    expect(preferences.getKeys(), contains(Constants.prefPassword));
    expect(session.rememberedPassword, isEmpty);
    expect(await session.restore(), isNull);
    refused.clear();
    await session.setRememberPassword(false);
    expect(disk.containsKey(Constants.prefPassword), isFalse);
    expect(session.pendingPreferenceChange, isNull);
  });

  test('enabling remembered passwords waits for the platform write', () async {
    await session.setRememberPassword(false);
    refused.add(Constants.prefRememberPassword);
    await expectLater(session.setRememberPassword(true), throwsStateError);
    expect(sawOptimisticChange, isTrue);
    expect(preferences.getBool(Constants.prefRememberPassword, true), isFalse);
    expect(
      session.pendingPreferenceChange,
      SchoolLoginPreferenceChange.enableRememberPassword,
    );
    refused.clear();
    await session.setRememberPassword(true);
    expect(disk[Constants.prefRememberPassword], isTrue);
    expect(disk.containsKey(Constants.prefPassword), isFalse);
    expect(session.pendingPreferenceChange, isNull);
  });

  for (final (String method, String key, String savedAccount, String password)
      in <(String, String, String, String)>[
        ('remove', Constants.prefPassword, 'TEST', 'test password'),
        ('setString', Constants.prefUsername, 'TEST', ''),
        ('setBool', Constants.prefRememberPassword, 'NEXT', ''),
        ('setString', Constants.prefPassword, 'NEXT', ''),
      ]) {
    test('account switch survives a rejected $method of $key', () async {
      session.dispose();
      session = newSession(newClient: _School.new);
      Future<ApiResult<GeneralResponse>?> switchAccount() => session.login(
        username: 'NEXT',
        password: 'next password',
        rememberPassword: true,
        autoLogin: true,
      );

      refused.add(key);
      refusedMethod = method;
      await expectLater(switchAccount(), throwsStateError);
      expect(sawOptimisticChange, isTrue);
      expect(session.isAuthenticated, isFalse);
      expect(preferences.getString(Constants.prefUsername, ''), savedAccount);
      expect(session.rememberedPassword, password);
      await ApPreferenceUtil.prefs!.reload();
      final SchoolLoginSession restarted = newSession();
      addTearDown(restarted.dispose);
      expect(preferences.getString(Constants.prefUsername, ''), savedAccount);
      expect(restarted.rememberedPassword, password);
      expect(await restarted.restore(), isNull);

      refused.clear();
      expect(await switchAccount(), isA<ApiSuccess<GeneralResponse>>());
      await ApPreferenceUtil.prefs!.reload();
      expect(preferences.getString(Constants.prefUsername, ''), 'NEXT');
      expect(restarted.rememberedPassword, 'next password');
      expect(preferences.getBool(Constants.prefAutoLogin, false), isTrue);
    });
  }
}
