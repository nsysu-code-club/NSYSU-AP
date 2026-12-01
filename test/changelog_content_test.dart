import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/resources/image_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('published notes support the direct string lookup in 1.4.x', () async {
    final Map<String, dynamic> notes = (await FileAssets.changelogData)!;
    for (final MapEntry<String, dynamic> build in notes.entries) {
      final Map<String, dynamic> entry = build.value as Map<String, dynamic>;
      for (final String locale in <String>['zh-TW', 'en-US']) {
        expect(
          (entry[locale] as String).trim(),
          isNotEmpty,
          reason: '${build.key} $locale',
        );
      }
    }
    // CI build numbers are independent of the public patch version.
    for (int code = 20100; code <= 20106; code++) {
      final String version = code <= 20102 ? '2.1.0' : '2.1.1';
      final Map<String, dynamic> entry = notes['$code'] as Map<String, dynamic>;
      expect(entry['version'], version);
      expect(FileAssets.changelogForVersion(notes, version), entry);
    }
  });

  test('Japanese notes fall back to English and retain list formatting', () {
    expect(
      FileAssets.changelogContent(<String, dynamic>{
        'en-US': <String>['Fix login', 'Update translations'],
        'zh-TW': '修正登入',
      }, 'ja'),
      '* Fix login\n* Update translations',
    );
  });

  test('selected translation takes precedence over fallback', () {
    expect(
      FileAssets.changelogContent(<String, dynamic>{
        'ja': '更新しました',
        'en-US': 'Updated',
      }, 'ja'),
      '更新しました',
    );
  });

  test('empty or malformed notes try the next fallback', () {
    expect(
      FileAssets.changelogContent(<String, dynamic>{
        'ja': <String>[],
        'en-US': false,
        'zh-TW': '更新',
      }, 'ja'),
      '更新',
    );
    expect(FileAssets.changelogContent(null, 'ja'), isNull);
    expect(
      FileAssets.changelogContent(<String, dynamic>{'en-US': '  '}, 'ja'),
      isNull,
    );
  });
}
