import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:gutbook/ui/features/doctor/services/saved_file_result.dart';
import 'package:share_plus/share_plus.dart';
import 'package:web/web.dart' as web;

class AndroidDownloadsSaver {
  AndroidDownloadsSaver._();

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
    final blob = web.Blob(
      <JSUint8Array>[bytes.toJS].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.HTMLAnchorElement()
      ..href = url
      ..download = fileName
      ..style.display = 'none';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);

    return SavedFileResult(
      displayLocation: 'Browser Downloads ($fileName)',
    );
  }

  static Future<XFile> createShareFile({
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    return XFile.fromData(bytes, name: fileName, mimeType: mimeType);
  }

  static Future<String?> pickBackupJson() {
    final completer = Completer<String?>();
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = '.json,application/json';

    void finish(String? value) {
      if (!completer.isCompleted) {
        completer.complete(value);
      }
      input.remove();
    }

    input.onChange.listen((_) async {
      final file = input.files?.item(0);
      if (file == null) {
        finish(null);
        return;
      }
      try {
        final content = await file.text().toDart;
        finish(content.toDart);
      } catch (_) {
        finish(null);
      }
    });

    input.addEventListener(
      'cancel',
      ((web.Event _) => finish(null)).toJS,
    );

    input.style.display = 'none';
    web.document.body?.append(input);
    input.click();
    return completer.future;
  }

  static Future<void> openSavedPdf(SavedFileResult saved) async {
    // Browser downloads handle opening the saved PDF directly.
  }
}
