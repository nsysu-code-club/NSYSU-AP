import 'package:ap_common_core/ap_common_core.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';
import 'package:test/test.dart';

void main() {
  test(
    'replacing a session detaches its cookie jar and retires login',
    () async {
      final SelcrsHelper previous = SelcrsHelper.startSession()
        ..username = 'test'
        ..password = 'password'
        ..isLogin = true
        ..languageProvider = () => 'en';
      final SelcrsHelper active = SelcrsHelper.startSession();
      expect(SelcrsHelper.instance, same(active));
      expect(active.cookieJar, isNot(same(previous.cookieJar)));
      expect(active.isLogin, isFalse);
      expect(active.username, isEmpty);
      expect(active.language, 'eng');
      expect(previous.password, isEmpty);
      final ApiResult<GeneralResponse> obsolete = await previous.login(
        username: 'test',
        password: 'password',
      );
      expect(obsolete, isA<ApiError<GeneralResponse>>());
      expect(active.isLogin, isFalse);
    },
  );
}
