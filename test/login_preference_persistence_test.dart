import 'package:ap_common/ap_common.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';

import 'support/fake_school.dart';

void main() {
  final TestWidgetsFlutterBinding binding =
      TestWidgetsFlutterBinding.ensureInitialized();
  const String auto = Constants.prefAutoLogin;
  const String user = Constants.prefUsername;
  const String pass = Constants.prefPassword;
  const String profile = Constants.prefAutoLoginProfile;
  const MethodChannel storage = MethodChannel(
    'plugins.flutter.io/shared_preferences',
  );
  final ApPreferenceUtil prefs = ApPreferenceUtil();
  late Map<String, Object> disk;
  late SchoolLoginSession session;
  final Set<String> refused = <String>{};
  String? rejectedMethod;
  final Set<String> optimistic = <String>{};

  FakeSchool accept() => FakeSchool()..accept();
  SchoolLoginSession newSession() {
    final SchoolLoginSession s = SchoolLoginSession(prefs, newClient: accept);
    addTearDown(s.dispose);
    return s;
  }

  setUp(() async {
    refused.clear();
    optimistic.clear();
    rejectedMethod = null;
    disk = <String, Object>{auto: true, user: 'TEST', profile: 'saved'};
    binding.defaultBinaryMessenger.setMockMethodCallHandler(storage, (
      MethodCall call,
    ) async {
      if (call.method == 'getAll') {
        return <String, Object>{
          for (final String k in disk.keys) 'flutter.$k': disk[k]!,
        };
      }
      final Map<Object?, Object?> args =
          call.arguments as Map<Object?, Object?>;
      final String key = (args['key']! as String).substring('flutter.'.length);
      final Object? value = args['value'];
      if (refused.contains(key) &&
          (rejectedMethod == null || rejectedMethod == call.method)) {
        // SharedPreferences changes its cache before native persistence.
        if (ApPreferenceUtil.prefs!.get(key) == value) optimistic.add(key);
        return false;
      }
      if (value == null) return disk.remove(key) != null;
      disk[key] = value;
      return true;
    });

    await prefs.init(
      key: encrypt.Key.fromLength(32),
      iv: encrypt.IV.fromLength(16),
    );
    await ApPreferenceUtil.prefs!.reload();
    await prefs.setStringSecurity(pass, 'test password');
    session = newSession();
  });

  Future<void> checkRejected(Future<void> operation) async {
    await expectLater(operation, throwsStateError);
    expect(optimistic, unorderedEquals(refused));
    for (final String key in refused) {
      expect(ApPreferenceUtil.prefs!.get(key), disk[key]);
    }
    refused.clear();
  }

  for (final String? key in <String?>[auto, profile, null]) {
    test('logout retries rejected ${key ?? 'writes'} from disk', () async {
      refused.addAll(key == null ? <String>[auto, profile] : <String>[key]);
      await checkRejected(session.logout());
      expect(session.hasPendingLogoutCleanup, isTrue);
      expect(session.rememberedPassword, 'test password');
      expect(await session.restore(), isNull);
      await session.retryLogoutCleanup();
      expect(session.hasPendingLogoutCleanup, isFalse);
      await ApPreferenceUtil.prefs!.reload();
      expect(disk[auto], isFalse);
      expect(disk, isNot(contains(profile)));
      expect(disk[user], 'TEST');
      final SchoolLoginSession restarted = newSession();
      expect(restarted.rememberedPassword, 'test password');
      expect(await restarted.restore(), isNull);
    });
  }

  for (final (String method, String key, String owner, String password)
      in <(String, String, String, String)>[
        ('remove', pass, 'TEST', 'test password'),
        ('setString', user, 'TEST', ''),
        ('setString', pass, 'NEXT', ''),
      ]) {
    test('account switch survives a rejected $method of $key', () async {
      Future<ApiResult<GeneralResponse>?> switchAccount() =>
          session.loginAs('NEXT', password: 'next password');
      rejectedMethod = method;
      refused.add(key);
      await checkRejected(switchAccount());
      expect(session.isAuthenticated, isFalse);
      await ApPreferenceUtil.prefs!.reload();
      final SchoolLoginSession restarted = newSession();
      expect(disk[user], owner);
      expect(restarted.rememberedPassword, password);
      expect(await restarted.restore(), isNull);

      expect(await switchAccount(), isA<ApiSuccess<GeneralResponse>>());
      await ApPreferenceUtil.prefs!.reload();
      expect(disk[user], 'NEXT');
      expect(restarted.rememberedPassword, 'next password');
      expect(disk[auto], isTrue);
    });
  }
}
