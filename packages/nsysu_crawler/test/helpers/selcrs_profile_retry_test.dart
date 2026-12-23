import 'dart:async';
import 'dart:typed_data';

import 'package:ap_common_core/ap_common_core.dart';
import 'package:dio/dio.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';
import 'package:test/test.dart';

const String _freshProfile = '''
<table><tr><td>Department</td><td>Test</td><td>Class</td><td>QA</td>
<td>ID</td><td>QA01</td><td>Name</td><td>Test Student</td>
<td>Email</td><td></td></tr></table>
''';

// Replaces Dio's network adapter for every request, including re-logins.
class _SchoolTransport implements HttpClientAdapter {
  int expired = 0;
  int profiles = 0;
  int scores = 0;
  int courses = 0;
  bool reject = false;
  bool identityPage = false;
  Completer<void>? pair;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    switch (options.uri.path) {
      case '/menu4/tools/changedat.asp':
        if (++profiles > expired) {
          return ResponseBody.fromString(_freshProfile, 200);
        }
        // Each concurrent fetch must see an expiry before either can retry.
        if (pair case final Completer<void> barrier) {
          if (profiles.isEven) {
            pair = Completer<void>();
            barrier.complete();
          }
          await barrier.future;
        }
        return ResponseBody.fromString(SelcrsHelper.courseTimeoutText, 200);
      case '/scoreqry/sco_query_prs_sso2.asp':
        scores++;
        if (identityPage) return ResponseBody.fromString('學生身分確認', 200);
        if (reject) return ResponseBody.fromString('資料錯誤請重新輸入', 200);
        return ResponseBody.fromString('', 302);
      case '/menu4/Studcheck_sso2.asp':
        courses++;
        return ResponseBody.fromString('', 302);
      default:
        throw StateError('Unexpected request to ${options.uri.path}');
    }
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late SelcrsHelper helper;
  late _SchoolTransport server;

  setUp(() {
    server = _SchoolTransport();
    helper = SelcrsHelper()
      ..username = 'QA01'
      ..password = 'fixture'
      ..isLogin = true
      ..reLoginCount = 3;
    helper.dio.httpClientAdapter = server;
  });
  tearDown(() => helper.dio.close(force: true));

  Future<void> fetchProfile() async {
    final ApiResult<UserInfo> result = await helper.getUserInfo();
    expect((result as ApiSuccess<UserInfo>).data.id, 'QA01');
    expect(helper.reLoginCount, 3);
  }

  for (final int expired in <int>[5, 6]) {
    test('five retries per fetch with $expired expired pages', () async {
      server.expired = expired;
      if (expired == 6) {
        expect(await helper.getUserInfo(), isA<ApiError<UserInfo>>());
        expect(server.profiles, 6);
      }
      await fetchProfile();
      expect(server.profiles, expired + 1);
      expect(server.scores, 5);
      expect(server.courses, 5);
    });
  }

  test('simultaneous fetches have independent retry budgets', () async {
    server
      ..expired = 10
      ..pair = Completer<void>();
    await Future.wait<void>(<Future<void>>[
      fetchProfile(),
      fetchProfile(),
    ]).timeout(const Duration(seconds: 3));
    expect(server.profiles, 12);
    expect(server.courses, 10);
  });

  test(
    'exhausted identity retries do not invalidate saved credentials',
    () async {
      server.identityPage = true;
      final ApiResult<GeneralResponse> result = await helper.login(
        username: 'QA01',
        password: 'fixture',
        errorCount: 5,
      );
      expect(
        (result as ApiError<GeneralResponse>).response.statusCode,
        SelcrsHelper.identityRetriesExhausted,
      );
    },
  );

  test('rejected reauthentication stops immediately', () async {
    server
      ..expired = 1
      ..reject = true;
    final ApiResult<UserInfo> result = await helper.getUserInfo();
    expect((result as ApiError<UserInfo>).response.statusCode, 400);
    expect(server.profiles, 1);
    expect(server.scores, 1);
    expect(server.courses, 0);
  });
}
