import 'dart:convert';
import 'dart:typed_data';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/pages/study/score_page.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

void main() {
  setUpAll(() async {
    registerApCommonService();
    await setApLocale(AppLocale.zhHantTw);
  });
  testWidgets('expired grade session displays the localized sign-in prompt', (
    WidgetTester tester,
  ) async {
    final SelcrsHelper helper = SelcrsHelper.instance;
    final Dio original = helper.dio;
    helper.dio = Dio()
      ..interceptors.add(InterceptorsWrapper(onRequest: _showLoginForm));
    addTearDown(() {
      helper.dio.close();
      helper.dio = original;
    });
    await tester.pumpWidget(
      TranslationProvider(child: MaterialApp(home: ScorePage())),
    );
    await tester.pumpAndSettle();
    expect(find.text(ap.tokenExpiredContent), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void _showLoginForm(RequestOptions request, RequestInterceptorHandler handler) {
  const String html =
      '<form action="sco_query_loginchk.asp"><input type="password"></form>';
  handler.resolve(
    Response<Uint8List>(
      requestOptions: request,
      statusCode: 200,
      data: Uint8List.fromList(utf8.encode(html)),
    ),
  );
}
