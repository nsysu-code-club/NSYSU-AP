import 'package:ap_common/ap_common.dart';
import 'package:ap_common_firebase/ap_common_firebase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/utils/utils.dart';

class _RemoteConfig extends Fake implements FirebaseRemoteConfig {
  _RemoteConfig(this.activeBuild);
  int activeBuild;
  bool online = false;

  @override
  Future<bool> fetchAndActivate() async {
    if (!online) {
      throw FirebaseException(
        plugin: 'firebase_remote_config',
        code: 'fetch-failed',
      );
    }
    activeBuild = 20106;
    return true;
  }

  @override
  int getInt(String key) => activeBuild;

  @override
  bool getBool(String key) => activeBuild > 0;

  @override
  String getString(String key) =>
      activeBuild > 0 ? 'Notes for $activeBuild' : '';
}

void main() {
  test(
    'uses the activated target offline and refreshes on reconnect',
    () async {
      final _RemoteConfig config = _RemoteConfig(0);
      expect((await Utils.getUpdateVersion(config)).code, 0);
      config.activeBuild = 20104;
      expect(
        await Utils.getUpdateVersion(config),
        const VersionInfo(
          code: 20104,
          isForceUpdate: true,
          content: 'Notes for 20104',
        ),
      );
      config.online = true;
      expect((await Utils.getUpdateVersion(config)).code, 20106);
    },
  );
}
