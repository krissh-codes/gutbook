import 'dart:io';
import 'package:flutter/services.dart';
import 'package:gutbook/ui/features/doctor/services/saved_file_result.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class AndroidDownloadsSaver {
  AndroidDownloadsSaver._();

  static const MethodChannel _channel = MethodChannel(
    'dev.krissh.gutbook/downloads',
  );

  static Future<SavedFileResult> savePdf({
    required String fileName,
    required Uint8List bytes,
  }) {
    return saveFile(
      fileName: fileName,
      mimeType: 'application/pdf',
      bytes: bytes,
    );
  }

  static Future<SavedFileResult> saveFile({
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    final safeName = p.basename(fileName.trim());
    if (safeName.isEmpty || safeName == '.' || safeName == '..') {
      throw ArgumentError.value(fileName, 'fileName', 'Invalid file name.');
    }
    if (Platform.isAndroid) {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'saveFileToDownloads',
        <String, dynamic>{
          'fileName': safeName,
          'mimeType': mimeType,
          'bytes': bytes,
        },
      );
      if (result != null) {
        return SavedFileResult(
          displayLocation:
              result['displayLocation'] as String? ?? 'Downloads/$safeName',
          uri: result['uri'] as String?,
          path: result['path'] as String?,
        );
      }
    }

    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, safeName));
    await file.writeAsBytes(bytes, flush: true);
    return SavedFileResult(
      displayLocation: file.path,
      path: file.path,
    );
  }

  static Future<XFile> createShareFile({
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    final safeName = p.basename(fileName.trim());
    if (safeName.isEmpty || safeName == '.' || safeName == '..') {
      throw ArgumentError.value(fileName, 'fileName', 'Invalid file name.');
    }
    final tempDir = await getTemporaryDirectory();
    final tempFile = File(p.join(tempDir.path, safeName));
    await tempFile.writeAsBytes(bytes, flush: true);
    return XFile(tempFile.path, mimeType: mimeType);
  }

  static Future<String?> pickBackupJson() async {
    if (Platform.isAndroid) {
      return _channel.invokeMethod<String>('pickBackupJson');
    }
    return null;
  }

  static Future<void> openSavedPdf(SavedFileResult saved) async {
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
