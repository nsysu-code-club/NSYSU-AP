import 'dart:async';
import 'dart:io';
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

class _SchoolTransport implements HttpClientAdapter {
  _SchoolTransport(this.profileReply, {this.rejectLogin = false});

  final FutureOr<String> Function(int request) profileReply;
  final bool rejectLogin;
  int profileRequests = 0;
  int scoreRequests = 0;
  int courseRequests = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    switch (options.uri.path) {
      case '/menu4/tools/changedat.asp':
        return ResponseBody.fromString(
          await profileReply(++profileRequests),
          200,
        );
      case '/scoreqry/sco_query_prs_sso2.asp':
        scoreRequests++;
        if (rejectLogin) return ResponseBody.fromString('資料錯誤請重新輸入', 200);
        return ResponseBody.fromString('', 302);
      case '/menu4/Studcheck_sso2.asp':
        courseRequests++;
        return ResponseBody.fromString('', 302);
      default:
        throw StateError('Unexpected request to ${options.uri.path}');
    }
  }

  @override
  void close({bool force = false}) {}
}

SelcrsHelper _helper(_SchoolTransport transport) {
  final SelcrsHelper helper = SelcrsHelper()
    ..username = 'QA01'
    ..password = 'fixture'
    ..isLogin = true;
  helper.dio.httpClientAdapter = transport;
  addTearDown(() => helper.dio.close(force: true));
  return helper;
}

void _offlineTest(String name, Future<void> Function() body) {
  test(
    name,
    () => HttpOverrides.runZoned(
      body,
      createHttpClient: (_) =>
          throw StateError('Network disabled for this test'),
    ),
  );
}

void _expectProfile(ApiResult<UserInfo> result) {
  expect(result, isA<ApiSuccess<UserInfo>>());
  expect((result as ApiSuccess<UserInfo>).data.id, 'QA01');
}

void main() {
  _offlineTest(
    'accepts a valid profile after the fifth reauthentication',
    () async {
      final _SchoolTransport transport = _SchoolTransport(
        (int request) =>
            request <= 5 ? SelcrsHelper.courseTimeoutText : _freshProfile,
      );
      final SelcrsHelper helper = _helper(transport)..reLoginCount = 3;
      _expectProfile(await helper.getUserInfo());
      expect(transport.profileRequests, 6);
      expect(transport.scoreRequests, 5);
      expect(transport.courseRequests, 5);
      expect(helper.reLoginCount, 3);
    },
  );

  _offlineTest(
    'stops on a sixth expired page and the next fetch can recover',
    () async {
      final _SchoolTransport transport = _SchoolTransport(
        (int request) =>
            request <= 6 ? SelcrsHelper.courseTimeoutText : _freshProfile,
      );
      final SelcrsHelper helper = _helper(transport);
      expect(await helper.getUserInfo(), isA<ApiError<UserInfo>>());
      expect(transport.profileRequests, 6);
      expect(transport.courseRequests, 5);
      _expectProfile(await helper.getUserInfo());
      expect(transport.profileRequests, 7);
      expect(transport.scoreRequests, 5);
      expect(transport.courseRequests, 5);
    },
  );

  _offlineTest(
    'two simultaneous fetches get independent reauthentication budgets',
    () async {
      final List<Completer<void>> pairs = List<Completer<void>>.generate(
        5,
        (_) => Completer<void>(),
      );
      final _SchoolTransport transport = _SchoolTransport((int request) async {
        if (request > 10) return _freshProfile;
        final Completer<void> pair = pairs[(request - 1) ~/ 2];
        if (request.isEven) pair.complete();
        await pair.future;
        return SelcrsHelper.courseTimeoutText;
      });
      final SelcrsHelper helper = _helper(transport);
      final List<ApiResult<UserInfo>> profiles = await Future.wait(
        <Future<ApiResult<UserInfo>>>[
          helper.getUserInfo(),
          helper.getUserInfo(),
        ],
      ).timeout(const Duration(seconds: 3));
      profiles.forEach(_expectProfile);
      expect(transport.profileRequests, 12);
      expect(transport.courseRequests, 10);
    },
  );

  _offlineTest(
    'returns a rejected reauthentication without fetching another profile',
    () async {
      final _SchoolTransport transport = _SchoolTransport(
        (_) => SelcrsHelper.courseTimeoutText,
        rejectLogin: true,
      );
      final SelcrsHelper helper = _helper(transport);
      final ApiResult<UserInfo> result = await helper.getUserInfo();
      expect(result, isA<ApiError<UserInfo>>());
      expect((result as ApiError<UserInfo>).response.statusCode, 400);
      expect(transport.profileRequests, 1);
      expect(transport.scoreRequests, 1);
      expect(transport.courseRequests, 0);
    },
  );
}
