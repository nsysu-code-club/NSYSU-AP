import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ap_common_core/ap_common_core.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:html/parser.dart' as html;
import 'package:nsysu_crawler/src/build_mode.dart';
import 'package:nsysu_crawler/src/models/student_leave.dart';
import 'package:nsysu_crawler/src/parsers/student_leave_parser.dart';
import 'package:nsysu_crawler/src/utils/big5/big5.dart';
import 'package:nsysu_crawler/src/utils/student_leave.dart';

part 'student_leave_transport.dart';

class _LeaveError implements Exception {
  const _LeaveError(this.status, this.message);
  final int status;
  final String message;

  GeneralResponse get response =>
      GeneralResponse(statusCode: status, message: message);
}

const _LeaveError _expired = _LeaveError(401, 'sis session expired');
const _LeaveError _invalidRequest = _LeaveError(
  400,
  'invalid student leave request',
);
const _LeaveError _invalidProof = _LeaveError(
  422,
  'invalid student leave proof response',
);

class StudentLeaveHelper {
  static const String baseUrl = sisBaseUrl;
  static const int attachmentUnavailableCode = 422;

  // Once a mutation has been sent, a missing response cannot rule out
  // success. Return the same indeterminate result as an unreadable reply.
  static const ApiSuccess<StudentLeaveSubmitResult> _unknownSubmission =
      ApiSuccess<StudentLeaveSubmitResult>(
        StudentLeaveSubmitResult(
          statusCode: null,
          body: '',
          confirmation: StudentLeaveConfirmation(
            sections: <StudentLeaveConfirmationSection>[],
            messages: <String>[],
            rawText: '',
          ),
        ),
      );
  static const ApiSuccess<StudentLeaveDeleteResult> _unknownDeletion =
      ApiSuccess<StudentLeaveDeleteResult>(
        StudentLeaveDeleteResult(statusCode: null, body: ''),
      );
  static final StudentLeaveHelper instance = StudentLeaveHelper();

  StudentLeaveHelper({Duration operationTimeout = const Duration(seconds: 90)})
    : assert(operationTimeout > Duration.zero),
      _operationTimeout = operationTimeout {
    initCookiesJar();
  }

  Dio dio = Dio(
    BaseOptions(
      responseType: ResponseType.bytes,
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      followRedirects: false,
    ),
  );
  late CookieJar cookieJar;

  bool isLogin = false;
  String username = '';
  final Duration _operationTimeout;
  Future<void> _sessionQueue = Future<void>.value();
  int _sessionGeneration = 0;
  CancelToken? _activeRequest;
  CancelToken _sessionCancelToken = CancelToken();
  // Only the exact immutable preview from this session can be submitted.
  // Resetting the session or submitting the form invalidates it.
  StudentLeaveConfirmForm? _pendingForm;
  final Map<String, DateTime> _authorizedDeletions = <String, DateTime>{};

  void initCookiesJar() {
    _resetSession();
  }

  void _resetSession({bool invalidateQueuedOperations = true}) {
    isLogin = false;
    username = '';
    _activeRequest?.cancel('student leave session reset');
    if (!_sessionCancelToken.isCancelled) {
      _sessionCancelToken.cancel('student leave session reset');
    }
    _sessionCancelToken = CancelToken();
    if (invalidateQueuedOperations) _sessionGeneration++;
    _pendingForm = null;
    _authorizedDeletions.clear();
    cookieJar = CookieJar();
    dio.interceptors.removeWhere(
      (Interceptor interceptor) => interceptor is CookieManager,
    );
    dio.interceptors.add(CookieManager(cookieJar));
  }

  void logout() {
    _resetSession();
  }

  Future<ApiResult<GeneralResponse>> login({
    required String username,
    required String password,
  }) => _run(() async {
    await _authenticate(username, password, force: true);
    return GeneralResponse.success();
  });

  Future<CancelToken> _authenticate(
    String user,
    String password, {
    bool force = false,
  }) async {
    if (!force && isLogin && username == user) return _sessionCancelToken;

    _resetSession(invalidateQueuedOperations: force);
    final CancelToken session = _sessionCancelToken;
    const _LeaveError loginError = _LeaveError(401, 'sis login error');
    try {
      final _Page loginPage = await _request(
        session,
        '$baseUrl/include/loginCheck.php',
        data: <String, String>{
          'tmpid': user,
          'tmpwd': password,
          'tmprole': 'stu',
        },
        loggingIn: true,
      );
      final String? ok = RegExp(
        r'''afterCheck\.php\?OK=([^"']+)''',
      ).firstMatch(loginPage.text)?.group(1);
      if (ok == null || ok.isEmpty) throw loginError;

      final Uri afterCheck = Uri.parse(
        '$baseUrl/include/afterCheck.php',
      ).replace(queryParameters: <String, String>{'OK': ok});
      await _request(session, afterCheck.toString(), loggingIn: true);
      final _Page main = await _request(
        session,
        '$baseUrl/main.php',
        loggingIn: true,
      );
      _checkSession(session);
      if (_isSessionExpired(main.text)) throw loginError;
      username = user;
      isLogin = true;
      return session;
    } on Exception {
      if (!session.isCancelled) {
        _resetSession(invalidateQueuedOperations: force);
      }
      rethrow;
    }
  }

  Future<ApiResult<StudentLeaveFormConstraints>> getLeaveFormConstraints({
    required String username,
    required String password,
  }) => _run(() async => _constraints(await _authenticate(username, password)));

  Future<StudentLeaveFormConstraints> _constraints(CancelToken session) async {
    await _request(session, _studentViewUrl(StudentLeaveSemester.current()));
    final _Page page = await _request(
      session,
      '$baseUrl/SLAMS/SLAMS_stuLeave_add.php',
    );
    return parseStudentLeaveFormConstraints(page.text) ??
        (throw const _LeaveError(
          503,
          'student leave form constraints unavailable',
        ));
  }

  Future<ApiResult<StudentLeavePreviewResult>> previewLeave({
    required String username,
    required String password,
    required StudentLeaveRequest request,
  }) => _run(() async {
    final CancelToken session = await _authenticate(username, password);
    final StudentLeaveFormConstraints constraints = await _constraints(session);
    if (constraints.validate(request) != null) throw _invalidRequest;
    final Object? data = await _submitData(request, constraints);
    if (data == null) {
      throw const _LeaveError(
        attachmentUnavailableCode,
        'attachment unavailable',
      );
    }

    final _Page page = await _request(
      session,
      '$baseUrl/SLAMS/SLAMS_stuLeave_add_view.php',
      data: data,
    );
    _checkSession(session);
    final StudentLeavePreview? preview = parseStudentLeavePreview(page.text);
    if (preview == null) throw const _InvalidConfirmation();
    _pendingForm = preview.form;
    return StudentLeavePreviewResult(
      statusCode: page.status,
      body: page.text,
      confirmation: preview.confirmation,
      confirmForm: preview.form,
    );
  });

  Future<ApiResult<StudentLeaveSubmitResult>> confirmLeave({
    required StudentLeaveConfirmForm confirmForm,
  }) => _run(() async {
    final Uri? uri = sisUri(
      confirmForm.action,
      allows: (String path) => path == confirmPath,
    );
    if (uri == null) {
      throw const _LeaveError(400, 'invalid sis confirmation action');
    }
    final CancelToken session = _activeSession;
    if (!identical(_pendingForm, confirmForm)) {
      throw const _LeaveError(
        409,
        'student leave confirmation session changed',
      );
    }
    _pendingForm = null;
    final Map<String, String> fields = Map<String, String>.of(
      confirmForm.fields,
    );
    final String? reason = fields['sla_cont'];
    if (reason != null) fields['sla_cont'] = _encodeSisReason(reason);
    final _Page page = await _request(session, uri.toString(), data: fields);
    return StudentLeaveSubmitResult(
      statusCode: page.status,
      body: page.text,
      confirmation: parseStudentLeaveConfirmation(page.text),
    );
  }, uncertainResult: () => _unknownSubmission);

  Future<ApiResult<List<StudentLeaveRecord>>> getLeaveRecords({
    required String username,
    required String password,
    StudentLeaveSemester? semester,
  }) => _run(() async {
    final CancelToken session = await _authenticate(username, password);
    final _Page page = await _request(
      session,
      _studentViewUrl(semester ?? StudentLeaveSemester.current()),
    );
    return tryParseStudentLeaveRecords(page.text) ??
        (throw const _LeaveError(
          503,
          'student leave records page unavailable',
        ));
  });

  Future<ApiResult<Uint8List>> downloadProof({
    required String username,
    required String password,
    required String proofUrl,
  }) => _run(() async {
    final Uri? uri = proofUri(proofUrl);
    if (uri == null) throw _invalidProof;
    final CancelToken session = await _authenticate(username, password);
    final Uint8List bytes = await _download(session, uri);
    if (!_hasPdfSignature(bytes)) {
      _checkSession(session, big5.decode(bytes));
      throw _invalidProof;
    }
    return bytes;
  });

  Future<ApiResult<GeneralResponse>> checkLeaveDeletion({
    required String username,
    required String password,
    required String leaveNumber,
  }) => _run(() async {
    await _checkDeletion(username, password, leaveNumber);
    return GeneralResponse.success();
  });

  Future<void> _checkDeletion(
    String user,
    String password,
    String number,
  ) async {
    if (!_isValidLeaveNumber(number)) throw _invalidRequest;
    final CancelToken session = await _authenticate(user, password);
    // SIS isTcheck() posts with query parameters, not body fields.
    final _Page page = await _request(
      session,
      _leaveMaintenanceUri(number, 'check').toString(),
      data: const <String, String>{},
    );
    _checkSession(session);
    switch (_parseLeaveDeletionCheck(page.text)) {
      case 'F':
        _authorizedDeletions[number] = DateTime.now().add(
          const Duration(seconds: 30),
        );
      case 'T':
        throw const _LeaveError(
          409,
          'student leave record already reviewed; deletion is not allowed',
        );
      default:
        throw const _LeaveError(
          503,
          'student leave deletion check returned an unexpected response',
        );
    }
  }

  Future<ApiResult<StudentLeaveDeleteResult>> deleteLeave({
    required String leaveNumber,
  }) => _run(
    () => _delete(leaveNumber),
    preserveDeletionAuthorization: true,
    uncertainResult: () => _unknownDeletion,
  );

  Future<ApiResult<StudentLeaveDeleteResult>> checkAndDeleteLeave({
    required String username,
    required String password,
    required String leaveNumber,
  }) {
    bool deleting = false;
    return _run(() async {
      await _checkDeletion(username, password, leaveNumber);
      deleting = true;
      return _delete(leaveNumber);
    }, uncertainResult: () => deleting ? _unknownDeletion : null);
  }

  Future<StudentLeaveDeleteResult> _delete(String number) async {
    final CancelToken session = _activeSession;
    final DateTime? expires = _authorizedDeletions.remove(number);
    if (!_isValidLeaveNumber(number) ||
        expires == null ||
        DateTime.now().isAfter(expires)) {
      throw const _LeaveError(
        409,
        'student leave deletion must be checked first',
      );
    }
    final _Page page = await _request(
      session,
      _leaveMaintenanceUri(number, 'del').toString(),
      data: const <String, String>{},
      acceptServiceUnavailable: true,
    );
    return StudentLeaveDeleteResult(statusCode: page.status, body: page.text);
  }

  CancelToken get _activeSession {
    if (!isLogin || username.isEmpty) throw _expired;
    return _sessionCancelToken;
  }

  void _checkSession(CancelToken session, [String? text]) {
    if (session.isCancelled) throw _expired;
    if (text != null && _isSessionExpired(text)) {
      _resetSession();
      throw _expired;
    }
  }

  // Serialize SIS operations, invalidating queued requests on logout. An
  // automatic login can rotate the cookie jar within the same generation.
  Future<ApiResult<T>> _run<T>(
    Future<T> Function() operation, {
    bool preserveDeletionAuthorization = false,
    ApiSuccess<T>? Function()? uncertainResult,
  }) async {
    final int generation = _sessionGeneration;
    final Future<void> previous = _sessionQueue;
    final Completer<void> release = Completer<void>();
    _sessionQueue = release.future;
    await previous;
    try {
      if (generation != _sessionGeneration) throw _expired;
      if (!preserveDeletionAuthorization) _authorizedDeletions.clear();
      return await operation()
          .then<ApiResult<T>>(ApiSuccess<T>.new)
          .timeout(
            _operationTimeout,
            onTimeout: () {
              _resetSession();
              return uncertainResult?.call() ??
                  ApiError<T>(
                    const GeneralResponse(
                      statusCode: 408,
                      message: 'student leave operation timed out',
                    ),
                  );
            },
          );
    } on _LeaveError catch (e) {
      return ApiError<T>(e.response);
    } on _InvalidConfirmation {
      return ApiError<T>(GeneralResponse.unknownError());
    } on Exception catch (e) {
      final ApiSuccess<T>? uncertain = uncertainResult?.call();
      if (e is DioException && e.response?.statusCode == 401) {
        if (generation != _sessionGeneration) {
          return ApiError<T>(_expired.response);
        }
        _resetSession();
        // Never replay a write whose outcome is uncertain.
        return uncertain ?? ApiError<T>(_expired.response);
      }
      if (uncertain != null) {
        if (generation != _sessionGeneration) {
          return ApiError<T>(_expired.response);
        }
        // A connect timeout precedes the POST body. Later timeouts may
        // mean SIS applied the change but its response was lost.
        if (e is DioException && e.type == DioExceptionType.connectionTimeout) {
          return ApiFailure<T>(e);
        }
        return uncertain;
      }
      if (e is DioException) return ApiFailure<T>(e);
      if (kCrawlerDebugMode) rethrow;
      return ApiError<T>(GeneralResponse.unknownError());
    } finally {
      release.complete();
    }
  }
}

class _InvalidConfirmation implements Exception {
  const _InvalidConfirmation();
}
