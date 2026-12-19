import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<String> fetchLatestReleaseJson(Uri uri) async {
  if (uri.scheme != 'https') {
    throw ArgumentError.value(uri, 'uri', 'Only HTTPS URLs are allowed.');
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  try {
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
    request.headers.set(HttpHeaders.userAgentHeader, 'GutBook-Android');
    final response = await request.close().timeout(const Duration(seconds: 15));
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'GitHub API returned ${response.statusCode}',
        uri: uri,
      );
    }
    return body;
  } finally {
    client.close(force: true);
  }
}

Future<String> downloadApkFile(
  Uri uri,
  String fileName, {
  void Function(double progress)? onProgress,
}) async {
  if (uri.scheme != 'https') {
    throw ArgumentError.value(uri, 'uri', 'Only HTTPS URLs are allowed.');
  }
  final safeName = p.basename(fileName.trim());
  if (safeName.isEmpty || safeName == '.' || safeName == '..') {
    throw ArgumentError.value(fileName, 'fileName', 'Invalid APK file name.');
  }

  final tempDir = await getTemporaryDirectory();
  final updatesDir = Directory(p.join(tempDir.path, 'updates'));
  if (!await updatesDir.exists()) {
    await updatesDir.create(recursive: true);
  }

  // Clean up older cached APKs before downloading the new one.
  await for (final entity in updatesDir.list()) {
    if (entity is File && entity.path.endsWith('.apk')) {
      try {
        await entity.delete();
      } catch (_) {}
    }
  }

  final targetFile = File(p.join(updatesDir.path, safeName));
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.userAgentHeader, 'GutBook-Android');
    final response = await request.close().timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Download failed with status ${response.statusCode}',
        uri: uri,
      );
    }

    final totalBytes = response.contentLength;
    var receivedBytes = 0;
    final sink = targetFile.openWrite();
    try {
      await for (final chunk in response) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0 && onProgress != null) {
          onProgress((receivedBytes / totalBytes).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }

    if (receivedBytes == 0) {
      throw const HttpException('Downloaded APK file is empty');
    }
    onProgress?.call(1.0);
    return targetFile.path;
  } finally {
    client.close(force: true);
  }
}
