import 'dart:typed_data';

import 'attachment_downloader_stub.dart'
    if (dart.library.html) 'attachment_downloader_web.dart'
    if (dart.library.io) 'attachment_downloader_io.dart';

Future<String?> saveOrDownloadAttachment({
  required Uint8List bytes,
  required String fileName,
  required String extension,
}) {
  return saveAttachmentImpl(
    bytes: bytes,
    fileName: fileName,
    extension: extension,
  );
}
