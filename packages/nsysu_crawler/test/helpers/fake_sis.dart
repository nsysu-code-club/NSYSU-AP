import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ap_common_core/ap_common_core.dart';
import 'package:dio/dio.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';
import 'package:test/test.dart';

/// Pauses a matching request so a test can interleave another operation.
class RequestGate {
  RequestGate([this.matches]);

  final bool Function(Uri)? matches;
  final _started = Completer<void>();
  final _released = Completer<void>();

  Future<void> get started => _started.future;
  void release() => _released.complete();

  Future<void> pause(RequestOptions request) async {
    if (matches?.call(request.uri) == false) return;
    _started.complete();
    await _released.future;
  }
}

/// Runs a real leave helper against an in-memory SIS. Pass username: null
/// for a logged-out session. Tests can override responses or pause requests.
class FakeSis implements HttpClientAdapter {
  FakeSis({
    this.responseFactory,
    this.beforeRequestBody,
    this.beforeResponse,
    String? username = 'student',
    Duration? timeout,
    this.confirmAction = 'SLAMS_stuLeave_add_act.php',
    this.reason = 'private leave reason',
  }) : helper = timeout == null
           ? StudentLeaveHelper()
           : StudentLeaveHelper(operationTimeout: timeout) {
    helper.dio.httpClientAdapter = this;
    addTearDown(helper.dio.close);
    if (username != null) {
      helper
        ..isLogin = true
        ..username = username;
    }
  }

  final ResponseBody Function(RequestOptions options)? responseFactory;
  final Future<void> Function(RequestOptions options)? beforeRequestBody;
  final Future<void> Function(RequestOptions options)? beforeResponse;

  Iterable<Uri> get requestUris => requests.map((request) => request.uri);
  final List<RequestOptions> requests = <RequestOptions>[];
  final List<Uint8List> requestBodies = <Uint8List>[];
  int _concurrentRequests = 0;
  int maxConcurrentRequests = 0;

  final StudentLeaveHelper helper;
  final String confirmAction;
  final String reason;

  Future<void> switchAccount() async {
    expect(
      await helper.login(username: 'student-b', password: 'password'),
      isA<ApiSuccess<GeneralResponse>>(),
    );
    expect(helper.username, 'student-b');
  }

  Future<ApiResult<List<StudentLeaveRecord>>> records([
    StudentLeaveSemester? semester,
  ]) => helper.getLeaveRecords(
    username: 'student',
    password: 'password',
    semester: semester,
  );

  Future<ApiResult<Uint8List>> downloadProof({
    String url = 'https://sis.nsysu.edu.tw/SLAMS/download.php?id=SL1130001',
  }) => helper.downloadProof(
    username: 'student',
    password: 'password',
    proofUrl: url,
  );

  Future<ApiResult<StudentLeaveDeleteResult>> checkAndDelete() =>
      helper.checkAndDeleteLeave(
        username: 'student',
        password: 'password',
        leaveNumber: 'SL1130001',
      );

  Future<ApiResult<GeneralResponse>> check([String number = 'SL1130001']) =>
      helper.checkLeaveDeletion(
        username: 'student',
        password: 'password',
        leaveNumber: number,
      );

  Future<ApiResult<StudentLeaveDeleteResult>> delete([
    String number = 'SL1130001',
  ]) => helper.deleteLeave(leaveNumber: number);

  Future<ApiResult<StudentLeavePreviewResult>> preview({
    StudentLeaveAttachment? attachment,
  }) => helper.previewLeave(
    username: 'student',
    password: 'password',
    request: StudentLeaveRequest(
      type: StudentLeaveType.values.first,
      startDateTime: DateTime(2026, 8, 11, 9),
      endDateTime: DateTime(2026, 8, 11, 10),
      reason: reason,
      attachment: attachment,
    ),
  );

  Future<StudentLeaveConfirmForm> previewForm() async {
    final result = await preview();
    expect(result, isA<ApiSuccess<StudentLeavePreviewResult>>());
    return (result as ApiSuccess<StudentLeavePreviewResult>).data.confirmForm;
  }

  Iterable<String?> get actions =>
      requestUris.map((uri) => uri.queryParameters['act']);
  String get lastBody => utf8.decode(requestBodies.last, allowMalformed: true);

  ResponseBody _respond(RequestOptions options) {
    if (options.uri.queryParameters['act'] == 'check') return htmlResponse('F');
    return htmlResponse(switch (options.uri.path) {
      '/include/loginCheck.php' =>
        '<a href="afterCheck.php?OK=NEW_TOKEN">continue</a>',
      '/SLAMS/SLAMS_student_view.php' => _emptyLeaveRecordsPage(),
      '/SLAMS/SLAMS_stuLeave_add.php' => File(
        'test/fixtures/student_leave_add_form.html',
      ).readAsStringSync(),
      '/SLAMS/SLAMS_stuLeave_add_view.php' => _leaveConfirmForm(
        action: confirmAction,
        reason: reason,
      ),
      _ => '<html>authenticated</html>',
    });
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    _concurrentRequests++;
    if (_concurrentRequests > maxConcurrentRequests) {
      maxConcurrentRequests = _concurrentRequests;
    }
    final BytesBuilder bodyBuilder = BytesBuilder(copy: false);
    try {
      await beforeRequestBody?.call(options);
      if (requestStream != null) {
        await for (final Uint8List chunk in requestStream) {
          bodyBuilder.add(chunk);
        }
      }
      requestBodies.add(bodyBuilder.takeBytes());
      await beforeResponse?.call(options);
      return responseFactory?.call(options) ?? _respond(options);
    } finally {
      _concurrentRequests--;
    }
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody htmlResponse(String body) {
  return ResponseBody.fromBytes(
    big5.encode(body),
    200,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>['text/html'],
    },
  );
}

String _leaveConfirmForm({required String action, required String reason}) =>
    '''
<form action="$action">
  <input name="Lclass" value="1">
  <input name="sub_Lclass" value="11">
  <input name="s_date" value="2026/08/11">
  <input name="s_time" value="09:00">
  <input name="e_date" value="2026/08/11">
  <input name="e_time" value="10:00">
  <textarea name="sla_cont">$reason</textarea>
</form>
''';

String _emptyLeaveRecordsPage() => '''
<table><tr>
 <th>請假單編號</th><th>學年</th><th>學期</th><th>假別</th><th>請假期間</th>
 <th>導師</th><th>系主任</th><th>任課教師</th><th>證明文件</th><th>維護</th>
</tr></table>
''';
