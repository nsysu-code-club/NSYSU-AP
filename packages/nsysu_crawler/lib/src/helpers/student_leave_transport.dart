part of 'student_leave_helper.dart';

typedef _Page = ({int? status, String text});

extension _Transport on StudentLeaveHelper {
  Future<_Page> _request(
    CancelToken session,
    String url, {
    Object? data,
    bool loggingIn = false,
    bool acceptServiceUnavailable = false,
  }) async {
    _checkSession(session);
    final Options options = Options(
      responseType: ResponseType.stream,
      contentType: data != null && data is! FormData
          ? Headers.formUrlEncodedContentType
          : null,
    );
    // Only deletion accepts HTTP 503 since SIS may already have deleted it.
    if (acceptServiceUnavailable) {
      options.validateStatus = (int? status) =>
          status == 503 || dio.options.validateStatus(status);
    }
    final Response<ResponseBody> response = data == null
        ? await dio.get<ResponseBody>(
            url,
            options: options,
            cancelToken: session,
          )
        : await dio.post<ResponseBody>(
            url,
            options: options,
            data: data,
            cancelToken: session,
          );
    final String text = big5.decode(
      await _read(response, limit: 2 * 1024 * 1024),
    );
    _checkSession(session, loggingIn ? null : text);
    return (status: response.statusCode, text: text);
  }

  Future<Uint8List> _download(CancelToken session, Uri uri) async {
    _checkSession(session);
    final Response<ResponseBody> response = await dio.get<ResponseBody>(
      uri.toString(),
      options: Options(responseType: ResponseType.stream),
      cancelToken: session,
    );
    final Uint8List bytes = await _read(
      response,
      limit: 10 * 1024 * 1024,
      proof: true,
    );
    _checkSession(session);
    return bytes;
  }

  Future<Uint8List> _read(
    Response<ResponseBody> response, {
    required int limit,
    bool proof = false,
  }) async {
    final ResponseBody? body = response.data;
    if (body == null) {
      if (proof) throw _invalidProof;
      throw DioException(
        requestOptions: response.requestOptions,
        message: 'missing student leave response body',
      );
    }
    Never tooLarge() {
      if (proof) throw _invalidProof;
      throw DioException(
        requestOptions: response.requestOptions,
        type: DioExceptionType.badResponse,
        message: 'student leave response exceeds the size limit',
      );
    }

    final int? length = int.tryParse(
      response.headers.value(Headers.contentLengthHeader) ?? '',
    );
    if (!proof && length != null && length > limit) {
      await body.stream.listen((_) {}).cancel();
      tooLarge();
    }
    final BytesBuilder builder = BytesBuilder(copy: false);
    await for (final Uint8List chunk in body.stream) {
      if (builder.length + chunk.length > limit) tooLarge();
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  String _studentViewUrl(StudentLeaveSemester semester) {
    final String encodedId = Uri.encodeQueryComponent(
      base64.encode(utf8.encode(username)),
    );
    return '$sisBaseUrl/SLAMS/SLAMS_student_view.php?'
        'ID=$encodedId&GPID=07&APFLAG=49&search_type=year&'
        'school_year=${semester.schoolYear}&sem=${semester.semester}';
  }

  Uri _leaveMaintenanceUri(String leaveNumber, String action) {
    return Uri.parse('$sisBaseUrl/SLAMS/SLAMS_stuLeave_ischecked.php').replace(
      queryParameters: <String, String>{'SLA_SNO': leaveNumber, 'act': action},
    );
  }

  String? _parseLeaveDeletionCheck(String text) {
    // SIS can prefix its T/F result with these PHP diagnostics even when
    // deletion works in its web UI. Do not strip arbitrary HTML or errors.
    final RegExp warning = RegExp(
      r'^\s*(?:<br\s*/?>\s*)?<b>Warning</b>:\s*'
      r'(?:Undefined global variable \$_SESSION|'
      'Trying to access array offset on null|'
      r'Undefined variable \$(?:ITEM_NO|GROUP_ID))'
      r'\s+in\s+<b>[^<>\r\n]+[\\/]SLAMS[\\/]include[\\/]'
      r'(?:link_odbc|syear_sem)\.php</b>'
      r'\s+on line\s+<b>\d+</b>\s*<br\s*/?>\s*',
    );
    String remaining = text.trim();
    while (true) {
      final RegExpMatch? match = warning.firstMatch(remaining);
      if (match == null) break;
      remaining = remaining.substring(match.end).trim();
    }
    return remaining == 'T' || remaining == 'F' ? remaining : null;
  }

  bool _isSessionExpired(String text) =>
      text.contains('loginCheck.php') || text.contains('請重新登入');

  Future<Object?> _submitData(
    StudentLeaveRequest request,
    StudentLeaveFormConstraints constraints,
  ) async {
    final Map<String, dynamic> fields = <String, dynamic>{
      'Lclass': request.leaveClass,
      'class_name': request.type.code,
      'start_date': _formatDate(request.startDateTime),
      'start_time': leaveTime(request.startDateTime),
      'end_date': _formatDate(request.endDateTime),
      'end_time': leaveTime(request.endDateTime),
      'sla_cont': _encodeSisReason(request.reason.trim()),
    };
    final StudentLeaveAttachment? attachment = request.attachment;
    if (attachment == null || !attachment.hasData) {
      return fields.cast<String, String>();
    }
    final Uint8List attachmentBytes;
    try {
      final Uint8List? loadedBytes = await _attachmentBytes(
        attachment,
        maxBytes: constraints.maxAttachmentBytes,
      );
      if (loadedBytes == null || !_hasPdfSignature(loadedBytes)) return null;
      attachmentBytes = loadedBytes;
    } on Exception catch (_) {
      return null;
    }
    if (constraints.validate(
          request,
          attachmentSizeBytes: attachmentBytes.length,
        ) !=
        null) {
      return null;
    }
    fields['upload_file'] = MultipartFile.fromBytes(
      attachmentBytes,
      filename: attachment.fileName,
      contentType: DioMediaType('application', 'pdf'),
    );
    return FormData.fromMap(fields);
  }

  Future<Uint8List?> _attachmentBytes(
    StudentLeaveAttachment attachment, {
    required int maxBytes,
  }) async {
    final Uint8List? bytes = attachment.bytes;
    if (bytes != null) return Uint8List.fromList(bytes);

    final String? filePath = attachment.filePath;
    if (filePath == null || filePath.trim().isEmpty) return null;
    final File file = File(filePath);
    final RandomAccessFile openedFile = await file.open();
    try {
      final int fileLength = await openedFile.length();
      if (fileLength <= 0 || fileLength > maxBytes) return null;
      final Uint8List loadedBytes = await openedFile.read(maxBytes + 1);
      if (loadedBytes.isEmpty || loadedBytes.length > maxBytes) return null;
      return loadedBytes;
    } finally {
      await openedFile.close();
    }
  }

  bool _hasPdfSignature(Uint8List bytes) =>
      String.fromCharCodes(bytes.take(1024)).contains('%PDF-');

  String _formatDate(DateTime dateTime) {
    final String month = dateTime.month.toString().padLeft(2, '0');
    final String day = dateTime.day.toString().padLeft(2, '0');
    return '${dateTime.year}-$month-$day';
  }

  String _encodeSisReason(String value) {
    // The live SIS forms run encodeURI before browser form serialization.
    // Form decoding removes only the transport layer added around this value.
    return Uri.encodeFull(value);
  }

  bool _isValidLeaveNumber(String value) =>
      RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(value);
}
