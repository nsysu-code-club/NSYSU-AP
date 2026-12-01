import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:nsysu_crawler/src/utils/big5/big5.dart';

String base64md5(String text) {
  final List<int> bytes = utf8.encode(text);
  final Digest digest = md5.convert(bytes);
  return base64.encode(digest.bytes);
}

String uriEncodeBig5(String text) {
  final List<int> list = big5.encode(text);
  final StringBuffer buffer = StringBuffer();
  for (final int value in list) {
    buffer.write('%${value.toRadixString(16)}');
  }
  return buffer.toString();
}

/// The score system serves both UTF-8 pages and legacy Big5 redirect bodies.
String decodeSelcrsHtml(List<int>? bytes, String? contentType) {
  if (bytes == null) {
    throw const FormatException('Empty selcrs response');
  }
  if (bytes.isEmpty) return '';
  if (bytes.length >= 3 &&
      bytes[0] == 0xef &&
      bytes[1] == 0xbb &&
      bytes[2] == 0xbf) {
    return utf8.decode(bytes);
  }
  final RegExp charset = RegExp(
    r'''charset\s*=\s*['"]?([a-z0-9_-]+)''',
    caseSensitive: false,
  );
  final String prefix = String.fromCharCodes(bytes.take(1024));
  final String? meta = RegExp(
    r'<meta\s+[^>]*\bcharset\s*=[^>]*>',
    caseSensitive: false,
  ).firstMatch(prefix)?.group(0);
  final String? declared =
      (charset.firstMatch(contentType ?? '') ?? charset.firstMatch(meta ?? ''))
          ?.group(1)
          ?.toLowerCase();
  const Set<String> big5Labels = <String>{
    'big5',
    'big-5',
    'cp950',
    'windows-950',
    'csbig5',
  };
  if (!big5Labels.contains(declared)) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      // Legacy IIS redirect pages often have no charset.
    }
  }
  final String decoded = big5.decode(bytes);
  if (decoded.contains('\uFFFD')) {
    // A stale Big5 declaration may accompany a valid UTF-8 page.
    return utf8.decode(bytes);
  }
  return decoded;
}
