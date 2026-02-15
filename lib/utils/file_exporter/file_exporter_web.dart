import 'dart:convert';
import 'dart:html' as html;

/// Export text content to a downloadable file in Flutter web.
///
/// Returns the file name once the download is triggered.
Future<String?> exportContentToFile({
  required String content,
  required String fileName,
  required String mimeType,
}) async {
  try {
    final bytes = utf8.encode(content);
    final blob = html.Blob([bytes], mimeType);
    final url = html.Url.createObjectUrlFromBlob(blob);

    final anchor = html.AnchorElement(href: url)
      ..download = fileName
      ..style.display = 'none';

    html.document.body?.children.add(anchor);
    anchor.click();
    html.document.body?.children.remove(anchor);
    html.Url.revokeObjectUrl(url);

    return fileName;
  } catch (_) {
    return null;
  }
}

