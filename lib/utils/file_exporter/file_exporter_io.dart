import 'dart:io';

import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';

/// Export text content to a file on mobile/desktop platforms and
/// try to open it with the default handler.
///
/// Returns the full path of the saved file, or `null` on failure.
Future<String?> exportContentToFile({
  required String content,
  required String fileName,
  required String mimeType,
}) async {
  try {
    // Prefer the user's Downloads directory when available, otherwise
    // fall back to the app documents directory.
    Directory? baseDir;
    try {
      baseDir = await getDownloadsDirectory();
    } catch (_) {
      // Some platforms may not support Downloads; ignore and fall back.
    }
    baseDir ??= await getApplicationDocumentsDirectory();

    final file = File('${baseDir.path}/$fileName');
    await file.writeAsString(content);

    // Attempt to open the file with the platform default app. We don't
    // need the returned result object here.
    await OpenFile.open(file.path);
    // We still return the path even if opening fails so the caller
    // can at least show where it was saved.
    return file.path;
  } catch (_) {
    return null;
  }
}

