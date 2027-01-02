import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ap_common_core/ap_common_core.dart';
import 'package:dio/dio.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';
import 'package:test/test.dart';

import 'helpers/fake_sis.dart';

void main() {
  test('HTTP 401 clears cookies and the next query logs in again', () async {
    final sis = FakeSis(
      responseFactory: (_) => ResponseBody.fromString('', 401),
    );
    final previous = sis.helper.cookieJar;
    final result = await sis.records();
    expect(sis.helper.isLogin, isFalse);
    expect(sis.helper.cookieJar, isNot(same(previous)));
    expect(
      (result as ApiError<List<StudentLeaveRecord>>).response.statusCode,
      401,
    );
    expect(sis.requests, hasLength(1));
    await sis.records();
    expect(sis.requestUris.last.path, '/include/loginCheck.php');
  });

  test('HTTP 401 during deletion expires the session without replay', () async {
    final sis = FakeSis(
      responseFactory: (options) =>
          options.uri.queryParameters['act'] == 'check'
          ? htmlResponse('F')
          : ResponseBody.fromString('', 401),
    );
    final result = await sis.checkAndDelete();
    expect(sis.helper.isLogin, isFalse);
    expect(sis.actions, ['check', 'del']);
    expect(
      (result as ApiSuccess<StudentLeaveDeleteResult>).data.looksSuccessful,
      isNull,
    );
  });

  test('replacing cookies requires login even for the same account', () async {
    final sis = FakeSis();
    final previous = sis.helper.cookieJar;
    sis.helper.initCookiesJar();

    expect(sis.helper.cookieJar, isNot(same(previous)));
    expect(sis.helper.isLogin, isFalse);
    expect(sis.helper.username, isEmpty);
    expect(await sis.records(), isA<ApiSuccess<List<StudentLeaveRecord>>>());
    expect(sis.requestUris.first.path, '/include/loginCheck.php');
    expect(sis.helper.username, 'student');
  });

  for (final marker in ['請重新登入', 'loginCheck.php']) {
    test('preview preserves $marker in the leave reason', () async {
      final sis = FakeSis(reason: marker);
      final form = await sis.previewForm();

      expect(form.fields['sla_cont'], marker);
      expect(sis.helper.isLogin, isTrue);
      expect(sis.helper.username, 'student');
    });
  }

  for (final notice in [
    '<p>請重新登入</p>',
    '<form action="/include/loginCheck.php"><input type="password"></form>',
  ]) {
    test('session expires for $notice outside the reason', () async {
      final sis = FakeSis(
        responseFactory: (_) =>
            htmlResponse('<textarea name="sla_cont">請重新登入</textarea>$notice'),
      );
      final result = await sis.records();

      expect(
        (result as ApiError<List<StudentLeaveRecord>>).response.statusCode,
        401,
      );
      expect(sis.helper.isLogin, isFalse);
      expect(sis.helper.username, isEmpty);
    });
  }

  test('login starts with a fresh cookie jar', () async {
    final sis = FakeSis(username: 'old-student');
    await sis.helper.cookieJar.saveFromResponse(
      Uri.parse(StudentLeaveHelper.baseUrl),
      <Cookie>[Cookie('SIS_SESSION', 'old-session')],
    );

    expect(sis.helper.dio.options.followRedirects, isFalse);

    final result = await sis.helper.login(
      username: 'new-student',
      password: 'password',
    );

    expect(result, isA<ApiSuccess<GeneralResponse>>());
    expect(sis.helper.isLogin, isTrue);
    expect(sis.helper.username, 'new-student');
    expect(sis.requests, hasLength(3));
    expect(
      sis.requests.first.headers[HttpHeaders.cookieHeader]?.toString(),
      anyOf(isNull, isNot(contains('old-session'))),
    );
    expect(sis.requestUris.elementAt(1).queryParameters['OK'], 'NEW_TOKEN');
  });

  test('login fails closed when the dynamic OK token is missing', () async {
    final sis = FakeSis(
      username: 'old-student',
      responseFactory: (_) => htmlResponse('<html>login failed</html>'),
    );

    final result = await sis.helper.login(
      username: 'new-student',
      password: 'wrong-password',
    );

    expect(result, isA<ApiError<GeneralResponse>>());
    expect(sis.helper.isLogin, isFalse);
    expect(sis.helper.username, isEmpty);
    expect(sis.requests, hasLength(1));
    expect(sis.requestUris.single.path, '/include/loginCheck.php');
  });

  test(
    'logout cancels an in-flight login without restoring the session',
    () async {
      final gate = RequestGate((uri) => uri.path == '/include/loginCheck.php');
      final sis = FakeSis(
        username: null,
        beforeResponse: gate.pause,
        responseFactory: (_) => htmlResponse(
          '<a href="afterCheck.php?OK=SHOULD_NOT_CONTINUE">continue</a>',
        ),
      );

      final login = sis.helper.login(username: 'student', password: 'password');
      await gate.started;
      sis.helper.logout();
      gate.release();
      final result = await login;

      expect(result, isNot(isA<ApiSuccess<GeneralResponse>>()));
      expect(sis.helper.isLogin, isFalse);
      expect(sis.helper.username, isEmpty);
      expect(sis.requests, hasLength(1));
    },
  );

  test('getLeaveRecords sends the selected academic semester', () async {
    final sis = FakeSis();

    final result = await sis.records(
      const StudentLeaveSemester(schoolYear: 113, semester: 1),
    );

    expect(result, isA<ApiSuccess<List<StudentLeaveRecord>>>());
    expect(
      sis.requestUris.single.queryParameters['ID'],
      base64.encode(utf8.encode('student')),
    );
    expect(sis.requestUris.single.queryParameters['school_year'], '113');
    expect(sis.requestUris.single.queryParameters['sem'], '1');
  });

  test('getLeaveRecords rejects unrecognized authenticated pages', () async {
    final sis = FakeSis(
      responseFactory: (_) => htmlResponse('<html>maintenance window</html>'),
    );

    final result = await sis.records(
      const StudentLeaveSemester(schoolYear: 113, semester: 1),
    );

    expect(result, isA<ApiError<List<StudentLeaveRecord>>>());
    expect(sis.requests, hasLength(1));
  });

  test('proof downloads stay in the authenticated Dio session', () async {
    final sis = FakeSis(
      responseFactory: (_) => htmlResponse('%PDF-1.7\nproof'),
    );

    final result = await sis.downloadProof();

    expect(result, isA<ApiSuccess<Uint8List>>());
    expect(
      (result as ApiSuccess<Uint8List>).data.sublist(0, 5),
      utf8.encode('%PDF-'),
    );
    expect(sis.requests, hasLength(1));
    expect(sis.requestUris.single.path, '/SLAMS/download.php');
    expect(sis.requests.single.followRedirects, isFalse);
  });

  test(
    'oversized proof cancels only its transfer and allows the next download',
    () async {
      int attempts = 0;
      final sis = FakeSis(
        responseFactory: (_) {
          if (++attempts == 1) {
            return ResponseBody.fromString(
              '%PDF-',
              200,
              headers: {
                Headers.contentLengthHeader: ['10485761'],
              },
            );
          }
          return htmlResponse('%PDF-1.7');
        },
      );
      expect(await sis.downloadProof(), isA<ApiError<Uint8List>>());
      expect(sis.requests.single.cancelToken?.isCancelled, isTrue);
      expect(await sis.downloadProof(), isA<ApiSuccess<Uint8List>>());
      expect(sis.requests, hasLength(2));
      expect(sis.requests.last.cancelToken?.isCancelled, isFalse);
    },
  );

  test('proof downloads reject untrusted URLs before any request', () async {
    final sis = FakeSis();

    final result = await sis.downloadProof(
      url: 'https://evil.example/SLAMS/download.php?id=SL1130001',
    );

    expect(result, isA<ApiError<Uint8List>>());
    expect(sis.requests, isEmpty);
  });

  test(
    'HTML responses reject declared and streamed oversized bodies',
    () async {
      const int maximumBytes = 2 * 1024 * 1024;
      final List<ResponseBody Function()> oversizedResponses =
          <ResponseBody Function()>[
            () => ResponseBody.fromBytes(
              Uint8List(maximumBytes + 1),
              200,
              headers: <String, List<String>>{
                Headers.contentLengthHeader: <String>['${maximumBytes + 1}'],
              },
            ),
            () => ResponseBody(
              Stream<Uint8List>.fromIterable(<Uint8List>[
                Uint8List(1024 * 1024),
                Uint8List(1024 * 1024 + 1),
              ]),
              200,
            ),
          ];

      for (final ResponseBody Function() responseFactory
          in oversizedResponses) {
        final sis = FakeSis(responseFactory: (_) => responseFactory());

        expect(
          await sis.records(),
          isA<ApiFailure<List<StudentLeaveRecord>>>(),
        );
        expect(sis.requests.single.cancelToken?.isCancelled, isTrue);
        expect(sis.helper.isLogin, isTrue);
      }
    },
  );

  test('rejected HTTP statuses do not start a response stream', () async {
    bool listened = false;
    Stream<Uint8List> body() async* {
      listened = true;
      yield Uint8List(10);
    }

    final sis = FakeSis(responseFactory: (_) => ResponseBody(body(), 500));
    expect(await sis.records(), isA<ApiFailure<List<StudentLeaveRecord>>>());
    await Future<void>.delayed(Duration.zero);
    expect(listened, isFalse);
  });

  test('stateful SIS requests are serialized', () async {
    final sis = FakeSis(
      beforeResponse: (_) =>
          Future<void>.delayed(const Duration(milliseconds: 10)),
    );

    await Future.wait([sis.records(), sis.records()]);

    expect(sis.requests, hasLength(2));
    expect(sis.maxConcurrentRequests, 1);
  });

  test('queued operations survive a shared implicit login', () async {
    final sis = FakeSis(username: null);

    final List<ApiResult<List<StudentLeaveRecord>>> results = await Future.wait(
      [sis.records(), sis.records()],
    );

    expect(results, everyElement(isA<ApiSuccess<List<StudentLeaveRecord>>>()));
    expect(sis.requestUris.map((Uri uri) => uri.path), <String>[
      '/include/loginCheck.php',
      '/include/afterCheck.php',
      '/main.php',
      '/SLAMS/SLAMS_student_view.php',
      '/SLAMS/SLAMS_student_view.php',
    ]);
    expect(sis.maxConcurrentRequests, 1);
  });

  test('logout invalidates in-flight and queued record requests', () async {
    final gate = RequestGate();
    final sis = FakeSis(beforeResponse: gate.pause);

    final first = sis.records();
    await gate.started;
    final queued = sis.records();
    sis.helper.logout();
    gate.release();

    expect(await first, isNot(isA<ApiSuccess<List<StudentLeaveRecord>>>()));
    expect(await queued, isNot(isA<ApiSuccess<List<StudentLeaveRecord>>>()));
    expect(sis.requests, hasLength(1));
    expect(sis.helper.isLogin, isFalse);
  });

  test('a total operation deadline cancels the active session', () async {
    final gate = RequestGate();
    final sis = FakeSis(
      timeout: const Duration(milliseconds: 20),
      beforeResponse: gate.pause,
    );

    final records = sis.records();
    await gate.started;
    final queued = sis.records();
    final result = await records;
    gate.release();

    expect(result, isA<ApiError<List<StudentLeaveRecord>>>());
    expect(await queued, isA<ApiError<List<StudentLeaveRecord>>>());
    expect(sis.requests, hasLength(1));
    expect(sis.helper.isLogin, isFalse);
    expect(sis.helper.username, isEmpty);
  });
}
