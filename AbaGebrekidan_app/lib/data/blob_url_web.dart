import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Browsers cannot play `assets/...` paths in a media element, so bundled
/// sample audio/video is exposed through a Blob URL. This is what makes the
/// demo build stream *and* seek instantly without any server.
Future<String> createBlobUrlFromBytes(List<int> bytes, String mimeType) async {
  final data = Uint8List.fromList(bytes);
  final blob = web.Blob(
    [data.toJS].toJS,
    web.BlobPropertyBag(type: mimeType),
  );
  return web.URL.createObjectURL(blob);
}

void revokeBlobUrl(String url) {
  if (url.isEmpty) return;
  try {
    web.URL.revokeObjectURL(url);
  } catch (_) {
    // Already revoked / not a blob URL - nothing to do.
  }
}
