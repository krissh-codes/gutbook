import 'dart:io';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class SavedPdfResult {
  const SavedPdfResult({
    required this.displayLocation,
    this.uri,
    this.path,
  });

  final String displayLocation;
  final String? uri;
  final String? path;
}

class AndroidDownloadsSaver {
  AndroidDownloadsSaver._();

  static const MethodChannel _channel = MethodChannel(
    'dev.krissh.gutbook/downloads',
  );

  static Future<SavedPdfResult> savePdf({
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (Platform.isAndroid) {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'savePdfToDownloads',
        <String, dynamic>{
          'fileName': fileName,
          'bytes': bytes,
        },
      );
      if (result != null) {
        return SavedPdfResult(
          displayLocation:
              result['displayLocation'] as String? ?? 'Downloads/$fileName',
          uri: result['uri'] as String?,
          path: result['path'] as String?,
        );
      }
    }

    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return SavedPdfResult(
      displayLocation: file.path,
      path: file.path,
    );
  }

  static Future<void> openSavedPdf(SavedPdfResult saved) async {
    if (saved.uri != null && Platform.isAndroid) {
      await _channel.invokeMethod<bool>(
        'openPdfUri',
        <String, dynamic>{'uri': saved.uri},
      );
      return;
    }
    if (saved.path != null) {
      await OpenFilex.open(saved.path!);
    }
  }
}
