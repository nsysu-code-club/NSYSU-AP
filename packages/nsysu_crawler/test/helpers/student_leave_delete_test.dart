import 'dart:io';

import 'package:ap_common_core/ap_common_core.dart';
import 'package:dio/dio.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';
import 'package:test/test.dart';

import 'fake_sis.dart';

void main() {
  final capturedResponse = File(
    'test/fixtures/student_leave_delete_check_warnings.html',
  ).readAsStringSync();

  test(
    'SIS F check permits check and delete POSTs with query parameters',
    () async {
      final sis = FakeSis(
        responseFactory: (RequestOptions options) {
          expect(options.method, 'POST');
          expect(options.uri.path, '/SLAMS/SLAMS_stuLeave_ischecked.php');
          expect(options.uri.queryParameters['SLA_SNO'], 'SL1130001');
          return htmlResponse(
            options.uri.queryParameters['act'] == 'check'
                ? ' \r\nF\n'
                : '假單刪除成功!',
          );
        },
      );

      final result = await sis.checkAndDelete();

      expect(result, isA<ApiSuccess<StudentLeaveDeleteResult>>());
      expect(
        (result as ApiSuccess<StudentLeaveDeleteResult>).data.looksSuccessful,
        isTrue,
      );
      expect(sis.actions, <String>['check', 'del']);
      expect(sis.requestBodies, everyElement(isEmpty));
    },
  );

  for (final type in [
    DioExceptionType.connectionTimeout,
    DioExceptionType.receiveTimeout,
  ]) {
    test('delete distinguishes $type without retrying', () async {
      final sis = FakeSis(
        beforeResponse: (RequestOptions options) async {
          if (options.uri.queryParameters['act'] == 'del') {
            throw DioException(requestOptions: options, type: type);
          }
        },
      );
      final result = await sis.checkAndDelete();
      if (type == DioExceptionType.connectionTimeout) {
        expect(result, isA<ApiFailure<StudentLeaveDeleteResult>>());
      } else {
        expect(
          (result as ApiSuccess<StudentLeaveDeleteResult>).data.looksSuccessful,
          isNull,
        );
      }
      expect(sis.actions, <String>['check', 'del']);
    });
  }

  for (final String step in <String>['check', 'del']) {
    test(
      'a deadline during $step only leaves an actual deletion uncertain',
      () async {
        final gate = RequestGate((uri) => uri.queryParameters['act'] == step);
        final sis = FakeSis(
          timeout: const Duration(milliseconds: 100),
          beforeResponse: gate.pause,
        );
        final result = await sis.checkAndDelete();
        gate.release();
        expect(sis.helper.isLogin, isFalse);
        if (step == 'check') {
          expect(result, isA<ApiError<StudentLeaveDeleteResult>>());
          expect(sis.requests, hasLength(1));
        } else {
          expect(
            (result as ApiSuccess<StudentLeaveDeleteResult>)
                .data
                .looksSuccessful,
            isNull,
          );
          expect(sis.requests, hasLength(2));
        }
      },
    );
  }

  test('SIS T check rejects deletion of an already reviewed record', () async {
    final sis = FakeSis(responseFactory: (_) => htmlResponse('T'));

    final result = await sis.checkAndDelete();

    expect(result, isA<ApiError<StudentLeaveDeleteResult>>());
    final GeneralResponse error =
        (result as ApiError<StudentLeaveDeleteResult>).response;
    expect(error.statusCode, 409);
    expect(error.message, contains('already reviewed'));
    expect(sis.requests, hasLength(1));
    expect(sis.requests.single.method, 'POST');
    expect(sis.requestUris.single.queryParameters['act'], 'check');
  });

  test(
    'HTTP 503 after deletion is unknown and never retries the POST',
    () async {
      final sis = FakeSis(
        responseFactory: (RequestOptions options) =>
            options.uri.queryParameters['act'] == 'check'
            ? htmlResponse('F')
            : ResponseBody.fromString('Service Unavailable', 503),
      );

      final result = await sis.checkAndDelete();

      expect(result, isA<ApiSuccess<StudentLeaveDeleteResult>>());
      final StudentLeaveDeleteResult data =
          (result as ApiSuccess<StudentLeaveDeleteResult>).data;
      expect(data.statusCode, 503);
      expect(data.looksSuccessful, isNull);
      expect(await sis.delete(), isA<ApiError<StudentLeaveDeleteResult>>());
      expect(sis.actions, <String>['check', 'del']);
    },
  );

  test('HTTP 503 during the check never sends a deletion POST', () async {
    final sis = FakeSis(
      responseFactory: (_) =>
          ResponseBody.fromString('Service Unavailable', 503),
    );

    final result = await sis.checkAndDelete();

    expect(result, isA<ApiFailure<StudentLeaveDeleteResult>>());
    expect(sis.requestUris, hasLength(1));
    expect(sis.requestUris.single.queryParameters['act'], 'check');
  });

  test(
    'observed SIS warnings preserve the final deletion check status',
    () async {
      for (final String status in <String>['F', 'T', 'unknown', '']) {
        final sis = FakeSis(
          responseFactory: (RequestOptions options) => htmlResponse(
            options.uri.queryParameters['act'] == 'check'
                ? capturedResponse.replaceFirst(RegExp(r'F\s*$'), status)
                : '假單刪除成功!',
          ),
        );

        final result = await sis.checkAndDelete();

        expect(
          sis.requests.map((RequestOptions request) => request.method),
          everyElement('POST'),
        );
        if (status == 'F') {
          expect(result, isA<ApiSuccess<StudentLeaveDeleteResult>>());
          expect(sis.actions, <String>['check', 'del']);
        } else {
          expect(result, isA<ApiError<StudentLeaveDeleteResult>>());
          expect(
            (result as ApiError<StudentLeaveDeleteResult>).response.statusCode,
            status == 'T' ? 409 : 503,
          );
          expect(sis.requests, hasLength(1));
        }
      }
    },
  );

  test(
    'unrecognized PHP errors followed by F cannot authorize deletion',
    () async {
      final sis = FakeSis(
        responseFactory: (_) => htmlResponse(
          capturedResponse.replaceFirst(
            'Undefined global variable',
            'Unknown database error',
          ),
        ),
      );

      final result = await sis.checkAndDelete();

      expect(result, isA<ApiError<StudentLeaveDeleteResult>>());
      expect(sis.requests, hasLength(1));
    },
  );

  test('leave deletion follows the SIS check then delete sequence', () async {
    final sis = FakeSis();

    const number = 'B1232450051150811';
    final checkResult = await sis.check(number);
    final result = await sis.delete(number);

    expect(checkResult, isA<ApiSuccess<GeneralResponse>>());
    expect(result, isA<ApiSuccess<StudentLeaveDeleteResult>>());
    expect(sis.requestUris, hasLength(2));
    expect(sis.actions, <String?>['check', 'del']);
    expect(sis.requestUris.map((Uri uri) => uri.queryParameters['SLA_SNO']), [
      number,
      number,
    ]);

    final int requestCount = sis.requests.length;
    expect(await sis.delete(number), isA<ApiError<StudentLeaveDeleteResult>>());
    expect(sis.requests, hasLength(requestCount));
  });

  test('leave deletion check rejects HTML and ambiguous responses', () async {
    const List<String> rejectedResponses = <String>[
      '',
      '<html>maintenance</html>',
      'false',
      'TF',
      '<html>F</html>',
      r'<b>Warning</b>: Undefined global variable $_SESSION<br />F',
      '<script>location.href="SLAMS_stuLeave_ischecked.php?SLA_SNO=SL1130001&act=del";</script>',
      '<p>SLAMS_stuLeave_ischecked.php?SLA_SNO=SL1130001&amp;act=del</p>',
      '''<!-- <script>location.href="SLAMS_stuLeave_ischecked.php?SLA_SNO=SL1130001&amp;act=del";</script> -->''',
      '''<script>location.href="SLAMS_stuLeave_ischecked.php?SLA_SNO=SL1130001&amp;SLA_SNO=OTHER&amp;act=del";</script>''',
      '''<script type="application/json">location.href="SLAMS_stuLeave_ischecked.php?SLA_SNO=SL1130001&amp;act=del";</script>''',
      '''<script src="delete.js">location.href="SLAMS_stuLeave_ischecked.php?SLA_SNO=SL1130001&amp;act=del";</script>''',
    ];

    for (final String response in rejectedResponses) {
      final sis = FakeSis(responseFactory: (_) => htmlResponse(response));

      expect(
        await sis.check(),
        isA<ApiError<GeneralResponse>>(),
        reason: response,
      );
      expect(await sis.delete(), isA<ApiError<StudentLeaveDeleteResult>>());
      expect(sis.requestUris.single.queryParameters['act'], 'check');
    }
  });

  test('leave deletion cannot bypass its check request', () async {
    final sis = FakeSis();

    expect(await sis.delete(), isA<ApiError<StudentLeaveDeleteResult>>());
    expect(sis.requests, isEmpty);
  });

  test(
    'an intervening session operation invalidates a deletion check',
    () async {
      final sis = FakeSis();

      expect(await sis.check(), isA<ApiSuccess<GeneralResponse>>());
      expect(await sis.records(), isA<ApiSuccess<List<StudentLeaveRecord>>>());
      expect(await sis.delete(), isA<ApiError<StudentLeaveDeleteResult>>());
      expect(sis.actions, <String?>['check', null]);
    },
  );

  test(
    'check and delete remain atomic against queued session requests',
    () async {
      final gate = RequestGate((uri) => uri.queryParameters['act'] == 'check');
      final sis = FakeSis(beforeResponse: gate.pause);

      final deletion = sis.checkAndDelete();
      await gate.started;
      final records = sis.records();
      gate.release();

      expect(await deletion, isA<ApiSuccess<StudentLeaveDeleteResult>>());
      expect(await records, isA<ApiSuccess<List<StudentLeaveRecord>>>());
      expect(sis.actions, <String?>['check', 'del', null]);
    },
  );

  test('a deletion check cannot cross a subsequent login session', () async {
    final sis = FakeSis();

    expect(await sis.check(), isA<ApiSuccess<GeneralResponse>>());
    await sis.switchAccount();
    final int requestCount = sis.requests.length;

    expect(await sis.delete(), isA<ApiError<StudentLeaveDeleteResult>>());
    expect(sis.requests, hasLength(requestCount));
  });
}
