// Shared rules for parsing SIS pages and issuing the corresponding requests.
const String sisBaseUrl = 'https://sis.nsysu.edu.tw';
const String confirmPath = '/SLAMS/SLAMS_stuLeave_add_act.php';

Uri? sisUri(String? value, {required bool Function(String path) allows}) {
  final Uri? uri = Uri.tryParse(value?.trim() ?? '');
  if (uri == null) return null;
  final Uri base = Uri.parse('$sisBaseUrl/SLAMS/');
  final Uri resolved = base.resolveUri(uri);
  if (resolved.scheme != base.scheme ||
      resolved.host != base.host ||
      resolved.port != base.port ||
      resolved.userInfo.isNotEmpty ||
      resolved.hasFragment ||
      !allows(resolved.path)) {
    return null;
  }
  return resolved;
}

Uri? proofUri(String? href) => sisUri(
  href,
  allows: (String path) =>
      path == '/SLAMS/download.php' || path.startsWith('/doctr02/'),
);

bool isLeaveTime(String value) =>
    RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(value);

String leaveTime(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
