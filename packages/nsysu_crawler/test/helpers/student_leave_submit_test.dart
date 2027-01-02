import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ap_common_core/ap_common_core.dart';
import 'package:dio/dio.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';
import 'package:test/test.dart';

import 'fake_sis.dart';

void main() {
  void expectEncodedReason(FakeSis sis) {
    final reason = sis.reason;
    final String body = utf8.decode(sis.requestBodies.last);
    final String encodedReason = Uri.encodeFull(reason);
    expect(
      body,
      contains('sla_cont=${Uri.encodeQueryComponent(encodedReason)}'),
    );
    expect(Uri.splitQueryString(body)['sla_cont'], encodedReason);
    expect(body, isNot(contains(reason)));
  }

  for (final int expiredStep in <int>[1, 2]) {
    test(
      'expired preparation session at step $expiredStep stops before posting',
      () async {
        int requestCount = 0;
        final sis = FakeSis(
          responseFactory: (_) {
            requestCount++;
            return htmlResponse(
              requestCount == expiredStep
                  ? '<a href="/include/loginCheck.php">login</a>'
                  : '<html>authenticated</html>',
            );
          },
        );
        await sis.helper.cookieJar.saveFromResponse(
          Uri.parse(StudentLeaveHelper.baseUrl),
          <Cookie>[Cookie('SIS_SESSION', 'expired-session')],
        );

        final result = await sis.preview();

        expect(result, isA<ApiError<StudentLeavePreviewResult>>());
        expect(sis.helper.isLogin, isFalse);
        expect(sis.helper.username, isEmpty);
        expect(sis.requests, hasLength(expiredStep));
        expect(
          sis.requestUris.map((Uri uri) => uri.path),
          isNot(contains('/SLAMS/SLAMS_stuLeave_add_view.php')),
        );
        expect(
          await sis.helper.cookieJar.loadForRequest(
            Uri.parse(StudentLeaveHelper.baseUrl),
          ),
          isEmpty,
        );
      },
    );
  }

  test(
    'authenticated preparation reaches the trusted preview endpoint',
    () async {
      final sis = FakeSis();

      final result = await sis.preview();

      expect(result, isA<ApiSuccess<StudentLeavePreviewResult>>());
      expect(sis.requests, hasLength(3));
      expect(sis.requests.last.method, 'POST');
      expect(sis.requestUris.last.path, '/SLAMS/SLAMS_stuLeave_add_view.php');
    },
  );

  test('getLeaveFormConstraints exposes the current SIS form rules', () async {
    final sis = FakeSis();

    final result = await sis.helper.getLeaveFormConstraints(
      username: 'student',
      password: 'password',
    );

    expect(result, isA<ApiSuccess<StudentLeaveFormConstraints>>());
    final StudentLeaveFormConstraints constraints =
        (result as ApiSuccess<StudentLeaveFormConstraints>).data;
    expect(constraints.maxReasonLength, 100);
    expect(constraints.maxAttachmentBytes, 1572864);
    expect(sis.requests, hasLength(2));
  });

  test(
    'preview mirrors JavaScript encodeURI before urlencoded serialization',
    () async {
      const String reason = '中文請假 / 50% & #1';
      final sis = FakeSis(reason: reason);

      final result = await sis.preview();

      expect(result, isA<ApiSuccess<StudentLeavePreviewResult>>());
      expectEncodedReason(sis);
    },
  );

  test(
    'multipart preview keeps the percent-encoded reason and PDF data',
    () async {
      const String reason = '附件請假測試';
      final sis = FakeSis(reason: reason);

      final result = await sis.preview(
        attachment: StudentLeaveAttachment(
          fileName: 'proof.PDF',
          bytes: Uint8List.fromList(utf8.encode('%PDF-1.7\nproof')),
        ),
      );

      expect(result, isA<ApiSuccess<StudentLeavePreviewResult>>());
      final String body = sis.lastBody;
      expect(body, contains(Uri.encodeFull(reason)));
      expect(body, contains('filename="proof.PDF"'));
      expect(body, contains('content-type: application/pdf'));
      expect(body, isNot(contains(reason)));
      expect(
        sis.requests.last.headers[Headers.contentTypeHeader].toString(),
        contains('multipart/form-data'),
      );
    },
  );

  test('multipart preview owns caller-provided mutable PDF bytes', () async {
    final Uint8List proofBytes = Uint8List.fromList(
      utf8.encode('%PDF-1.7\noriginal-proof'),
    );
    final gate = RequestGate(
      (uri) => uri.path == '/SLAMS/SLAMS_stuLeave_add_view.php',
    );
    final sis = FakeSis(beforeRequestBody: gate.pause);

    final preview = sis.preview(
      attachment: StudentLeaveAttachment(
        fileName: 'proof.pdf',
        bytes: proofBytes,
      ),
    );
    await gate.started;
    proofBytes.fillRange(0, proofBytes.length, 0x58);
    gate.release();

    expect(await preview, isA<ApiSuccess<StudentLeavePreviewResult>>());
    final String body = sis.lastBody;
    expect(body, contains('%PDF-1.7\noriginal-proof'));
  });

  test(
    'multipart preview validates PDF content loaded from a file path',
    () async {
      final Directory tempDirectory = await Directory.systemTemp.createTemp(
        'student-leave-test-',
      );
      addTearDown(() => tempDirectory.delete(recursive: true));
      final File proof = File('${tempDirectory.path}/proof.pdf');
      await proof.writeAsBytes(utf8.encode('%PDF-1.7\nproof'));

      final sis = FakeSis();

      final result = await sis.preview(
        attachment: StudentLeaveAttachment(
          fileName: 'proof.pdf',
          filePath: proof.path,
        ),
      );

      expect(result, isA<ApiSuccess<StudentLeavePreviewResult>>());
      expect(sis.requestUris.last.path, '/SLAMS/SLAMS_stuLeave_add_view.php');
      expect(sis.lastBody, contains('%PDF-1.7'));
    },
  );

  test('preview rejects invalid attachments before the preview POST', () async {
    final sis = FakeSis();

    final List<StudentLeaveAttachment> attachments = <StudentLeaveAttachment>[
      StudentLeaveAttachment(fileName: 'proof.pdf', bytes: Uint8List(1572865)),
      StudentLeaveAttachment(
        fileName: 'proof.jpg',
        bytes: Uint8List.fromList(<int>[1]),
      ),
      StudentLeaveAttachment(
        fileName: 'fake.pdf',
        bytes: Uint8List.fromList(utf8.encode('not a PDF')),
      ),
      const StudentLeaveAttachment(
        fileName: 'proof.pdf',
        filePath: '/missing/proof.pdf',
      ),
    ];

    for (final StudentLeaveAttachment attachment in attachments) {
      final int requestsBefore = sis.requests.length;
      final result = await sis.preview(attachment: attachment);
      expect(result, isA<ApiError<StudentLeavePreviewResult>>());
      if (attachment.filePath != null) {
        expect(
          (result as ApiError<StudentLeavePreviewResult>).response.statusCode,
          StudentLeaveHelper.attachmentUnavailableCode,
        );
      }
      expect(sis.requests.length, requestsBefore + 2);
      expect(
        sis.requestUris.skip(requestsBefore).map((Uri uri) => uri.path),
        isNot(contains('/SLAMS/SLAMS_stuLeave_add_view.php')),
      );
    }
  });

  test('confirmLeave only posts to the expected SIS endpoint', () async {
    final sis = FakeSis(
      confirmAction: 'SLAMS_stuLeave_add_act.php?token=expected',
    );

    const List<String> rejectedActions = <String>[
      '',
      'http://sis.nsysu.edu.tw/SLAMS/SLAMS_stuLeave_add_act.php',
      'https://example.com/collect',
      'https://sis.nsysu.edu.tw:444/SLAMS/SLAMS_stuLeave_add_act.php',
      'https://sis.nsysu.edu.tw/SLAMS/other.php',
      '//example.com/SLAMS/SLAMS_stuLeave_add_act.php',
    ];

    for (final String action in rejectedActions) {
      final result = await sis.helper.confirmLeave(
        confirmForm: StudentLeaveConfirmForm(
          action: action,
          fields: const <String, String>{'confirm': '1'},
        ),
      );
      expect(result, isA<ApiError<StudentLeaveSubmitResult>>(), reason: action);
    }
    expect(sis.requests, isEmpty);

    final StudentLeaveConfirmForm confirmForm = await sis.previewForm();
    final acceptedResult = await sis.helper.confirmLeave(
      confirmForm: confirmForm,
    );
    expect(acceptedResult, isA<ApiSuccess<StudentLeaveSubmitResult>>());
    expect(sis.requests, hasLength(4));
    expect(sis.requestUris.last.path, '/SLAMS/SLAMS_stuLeave_add_act.php');
    expect(sis.requestUris.last.queryParameters['token'], 'expected');
  });

  test(
    'confirmLeave mirrors the live confirmation form encodeURI behavior',
    () async {
      const String reason = '最終確認 / 50% & #1';
      final sis = FakeSis(reason: reason);

      final StudentLeaveConfirmForm confirmForm = await sis.previewForm();
      final result = await sis.helper.confirmLeave(confirmForm: confirmForm);

      expect(result, isA<ApiSuccess<StudentLeaveSubmitResult>>());
      expectEncodedReason(sis);
    },
  );

  bool isConfirmation(Uri uri) => uri.path.endsWith('add_act.php');

  for (final type in [
    DioExceptionType.connectionTimeout,
    DioExceptionType.receiveTimeout,
  ]) {
    test('confirmation distinguishes $type without replaying it', () async {
      final sis = FakeSis(
        beforeResponse: (options) async {
          if (isConfirmation(options.uri)) {
            throw DioException(requestOptions: options, type: type);
          }
        },
      );
      final form = await sis.previewForm();
      final result = await sis.helper.confirmLeave(confirmForm: form);
      if (type == DioExceptionType.connectionTimeout) {
        expect(result, isA<ApiFailure<StudentLeaveSubmitResult>>());
      } else {
        expect(
          (result as ApiSuccess<StudentLeaveSubmitResult>).data.looksSuccessful,
          isNull,
        );
      }
      expect(
        await sis.helper.confirmLeave(confirmForm: form),
        isA<ApiError<StudentLeaveSubmitResult>>(),
      );
      expect(sis.requestUris.where(isConfirmation), hasLength(1));
    });
  }

  test(
    'a session change takes precedence over a confirmation timeout',
    () async {
      final gate = RequestGate(isConfirmation);
      final sis = FakeSis(
        beforeResponse: (options) async {
          if (!isConfirmation(options.uri)) return;
          await gate.pause(options);
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionTimeout,
          );
        },
      );
      final form = await sis.previewForm();
      final pending = sis.helper.confirmLeave(confirmForm: form);
      await gate.started;
      sis.helper.logout();
      gate.release();
      final result = await pending;
      expect(
        (result as ApiError<StudentLeaveSubmitResult>).response.statusCode,
        401,
      );
    },
  );

  test('confirm forms are session-bound and single-use', () async {
    final sis = FakeSis();

    final StudentLeaveConfirmForm confirmForm = await sis.previewForm();
    final first = await sis.helper.confirmLeave(confirmForm: confirmForm);
    final int requestCount = sis.requests.length;
    final replay = await sis.helper.confirmLeave(confirmForm: confirmForm);

    expect(first, isA<ApiSuccess<StudentLeaveSubmitResult>>());
    expect(replay, isA<ApiError<StudentLeaveSubmitResult>>());
    expect(sis.requests, hasLength(requestCount));
  });

  test('a confirm form cannot cross a subsequent login session', () async {
    final sis = FakeSis();

    final StudentLeaveConfirmForm staleForm = await sis.previewForm();
    await sis.switchAccount();
    final int requestCount = sis.requests.length;
    final result = await sis.helper.confirmLeave(confirmForm: staleForm);

    expect(result, isA<ApiError<StudentLeaveSubmitResult>>());
    expect(sis.requests, hasLength(requestCount));
    expect(
      sis.requestUris.skip(3).map((Uri uri) => uri.path),
      isNot(contains('/SLAMS/SLAMS_stuLeave_add_act.php')),
    );
  });

  test('destructive follow-up requests require an active session', () async {
    final sis = FakeSis(username: null);

    final confirmResult = await sis.helper.confirmLeave(
      confirmForm: const StudentLeaveConfirmForm(
        action: 'SLAMS_stuLeave_add_act.php',
        fields: <String, String>{'confirm': '1'},
      ),
    );
    final deleteResult = await sis.delete();

    expect(confirmResult, isA<ApiError<StudentLeaveSubmitResult>>());
    expect(deleteResult, isA<ApiError<StudentLeaveDeleteResult>>());
    expect(sis.requests, isEmpty);
  });
}
