import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ap_common_core/ap_common_core.dart';
import 'package:dio/dio.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';
import 'package:test/test.dart';

class _Adapter implements HttpClientAdapter {
  final List<ResponseBody> replies = <ResponseBody>[];
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return replies.removeAt(0);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _reply(
  List<int> bytes, {
  int status = 200,
  String? location,
  String? contentType,
}) => ResponseBody.fromBytes(
  bytes,
  status,
  headers: <String, List<String>>{
    'content-type': <String>[contentType ?? 'text/html'],
    if (location != null) 'location': <String>[location],
  },
);

List<int> _fixture(String name) =>
    File('test/fixtures/$name').readAsBytesSync();

void main() {
  late _Adapter adapter;
  late SelcrsHelper helper;

  setUp(() {
    adapter = _Adapter();
    helper = SelcrsHelper();
    helper.dio.httpClientAdapter = adapter;
  });
  tearDown(() => helper.dio.close());

  Future<ApiResult<ScoreData>> scores({bool pre = false}) =>
      helper.getScoreData(year: '113', semester: '2', searchPreScore: pre);

  test('UTF-8 semester options retain the selected semester', () async {
    adapter.replies.add(_reply(_fixture('score_semester.html')));
    final ApiSuccess<ScoreSemesterData> result =
        await helper.getScoreSemesterData() as ApiSuccess<ScoreSemesterData>;
    expect(result.data.semester.text, '下學期');
  });

  for (final bool header in <bool>[true, false]) {
    test(
      'uses ${header ? 'HTTP' : 'meta'} charset for ambiguous Big5 bytes',
      () async {
        // C2 A2 is both Big5 瞽 and UTF-8 ¢.
        adapter.replies.add(
          _reply(<int>[
            ...ascii.encode(
              header
                  ? '<meta charset=utf-8>'
                  : '<meta http-equiv="Content-Type" content="text/html; charset=big5">',
            ),
            ...ascii.encode(
              '<select><option value=113>113</option></select><select><option value=2>',
            ),
            0xc2,
            0xa2,
            ...ascii.encode('</option></select>'),
          ], contentType: header ? 'text/html; charset="CP950"' : null),
        );
        final ApiSuccess<ScoreSemesterData> result =
            await helper.getScoreSemesterData()
                as ApiSuccess<ScoreSemesterData>;
        expect(result.data.semester.text, '瞽');
      },
    );
  }

  test(
    'Big5 detail retains individual grades, zero and unpublished statistics',
    () async {
      adapter.replies.add(_reply(_fixture('score_pending.cp950')));
      final ScoreData data = (await scores() as ApiSuccess<ScoreData>).data;
      expect(data.scores.first.title, '程式設計');
      expect(data.scores.first.finalScore, '0');
      expect(data.scores.last.finalScore, '--');
      expect(data.detail.creditEarned, 0);
      expect(data.detail.average, isNull);
      expect(data.detail.classRank, isNull);
      expect(data.detail.classPercentage, isNull);
    },
  );

  test('UTF-8 English labels, ASCII colons and published rank', () async {
    helper.languageProvider = () => 'en';
    final String html = utf8
        .decode(_fixture('score_data.html'))
        .replaceAll('：', ': ')
        .replaceAll('平均成績', 'Average');
    adapter.replies.add(_reply(utf8.encode(html)));
    final ScoreData data = (await scores() as ApiSuccess<ScoreData>).data;
    expect(adapter.requests.single.uri.queryParameters['LANGS'], 'eng');
    expect(data.detail.average, 86);
    expect(data.detail.classRank, '5/50');
    expect(data.detail.classPercentage, 90);
  });

  test(
    'an unpublished grade can be replaced by a Big5 preliminary grade',
    () async {
      adapter.replies.addAll(<ResponseBody>[
        _reply(_fixture('score_data.html')),
        _reply(
          big5.encode(
            '<table><tr><td>項目</td></tr><tr><td></td><td></td><td>期中</td><td>50</td><td>77</td><td>77</td><td></td></tr></table>',
          ),
        ),
      ]);
      final ScoreData data =
          (await scores(pre: true) as ApiSuccess<ScoreData>).data;
      expect(data.scores.last.finalScore, '77');
      expect(data.scores.last.isPreScore, isTrue);
      expect(adapter.requests.last.uri.queryParameters['ACTION'], '814');
    },
  );

  for (final bool accepted in <bool>[true, false]) {
    test(
      'recognizes the Big5 302 body when Dio ${accepted ? 'accepts' : 'rejects'} it',
      () async {
        if (accepted) {
          helper.dio.options.validateStatus = (int? status) => status == 302;
        }
        adapter.replies.add(
          _reply(_fixture('score_redirect.cp950'), status: 302),
        );
        final ApiError<ScoreSemesterData> result =
            await helper.getScoreSemesterData() as ApiError<ScoreSemesterData>;
        expect(result.response.statusCode, 401);
        expect(adapter.requests, hasLength(1));
      },
    );
  }

  test('a missing preliminary grade keeps the course unpublished', () async {
    adapter.replies.addAll(<ResponseBody>[
      _reply(_fixture('score_data.html')),
      _reply(
        utf8.encode(
          '<table><tr><td>item</td></tr><tr><td></td><td></td><td>quiz</td><td>50</td><td></td><td>--</td><td></td></tr></table>',
        ),
      ),
    ]);
    final ScoreData data =
        (await scores(pre: true) as ApiSuccess<ScoreData>).data;
    expect(data.scores.last.finalScore, '--');
    expect(data.scores.last.isPreScore, isFalse);
  });
  test('auth Location is sufficient even with an invalid 302 body', () async {
    adapter.replies.add(
      _reply(
        <int>[0xff],
        status: 302,
        location: 'sco_query_logout.asp?msg_eng=Invalid',
      ),
    );
    expect((await scores() as ApiError<ScoreData>).response.statusCode, 401);
  });

  for (final String html in <String>[
    '<form action="sco_query_loginchk.asp"><input name="PASSWD" type="password"></form>',
    '<a href="javascript:window.close()">Close</a><a href="sco_query_login.asp">Back to homepage</a>',
    '<p>請重新登錄</p>',
    '<p>Session has expired</p>',
  ]) {
    test('200 session page produces a sign-in result: $html', () async {
      adapter.replies.add(_reply(utf8.encode(html)));
      expect((await scores() as ApiError<ScoreData>).response.statusCode, 401);
    });
  }

  for (final bool recover in <bool>[true, false]) {
    test(
      'replays the same detail request once after sign-in, recovery=$recover',
      () async {
        helper.username = 'fixture';
        helper.password = 'fixture';
        adapter.replies.addAll(<ResponseBody>[
          _reply(_fixture('score_redirect.cp950'), status: 302),
          _reply(<int>[], status: 302), // score login
          _reply(<int>[], status: 302), // course login
          if (recover)
            _reply(_fixture('score_data.html'))
          else
            _reply(utf8.encode('請重新登錄')),
        ]);
        final ApiResult<ScoreData> result = await scores();
        if (recover) {
          expect((result as ApiSuccess<ScoreData>).data.scores, hasLength(3));
        } else {
          expect((result as ApiError<ScoreData>).response.statusCode, 401);
        }
        expect(adapter.requests, hasLength(4));
        expect(adapter.requests.last.uri, adapter.requests.first.uri);
        expect(adapter.requests.last.data, adapter.requests.first.data);
      },
    );
  }

  test('Big5 rejected credentials do not replay the grade request', () async {
    helper.username = 'fixture';
    helper.password = 'fixture';
    adapter.replies.addAll(<ResponseBody>[
      _reply(_fixture('score_redirect.cp950'), status: 302),
      _reply(big5.encode('資料錯誤請重新輸入')),
    ]);
    expect((await scores() as ApiError<ScoreData>).response.statusCode, 401);
    expect(adapter.requests, hasLength(2));
  });

  test(
    'unrelated redirect and HTTP failure retain their HTTP status',
    () async {
      for (final int status in <int>[302, 503]) {
        adapter.replies.add(
          _reply(
            utf8.encode('Maintenance'),
            status: status,
            location: 'unrelated.asp',
          ),
        );
        expect(
          (await scores() as ApiFailure<ScoreData>)
              .exception
              .response!
              .statusCode,
          status,
        );
      }
    },
  );

  test(
    'unreadable or unrelated 200 pages cannot become empty results',
    () async {
      for (final List<int> bytes in <List<int>>[
        <int>[0xff],
        <int>[],
        utf8.encode('<p>Maintenance</p>'),
        utf8.encode('<table><tr><td>Maintenance</td></tr></table>'),
      ]) {
        adapter.replies.add(_reply(bytes));
        expect(
          await helper.getScoreSemesterData(),
          isA<ApiError<ScoreSemesterData>>(),
        );
        adapter.replies.add(_reply(bytes));
        expect(await scores(), isA<ApiError<ScoreData>>());
      }
      adapter.replies.add(_reply(utf8.encode('<p>No grades available</p>')));
      expect((await scores() as ApiSuccess<ScoreData>).data.scores, isEmpty);
    },
  );
}
