/// Native platforms can hand asset keys and file paths straight to the media
/// players, so no blob indirection is needed.
Future<String> createBlobUrlFromBytes(List<int> bytes, String mimeType) async {
  return '';
}

void revokeBlobUrl(String url) {}
