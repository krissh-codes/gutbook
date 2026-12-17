Future<String> fetchLatestReleaseJson(Uri uri) {
  throw UnsupportedError('In-app GitHub release checks are not supported on web.');
}

Future<String> downloadApkFile(
  Uri uri,
  String fileName, {
  void Function(double progress)? onProgress,
}) {
  throw UnsupportedError('APK download is not supported on web.');
}
