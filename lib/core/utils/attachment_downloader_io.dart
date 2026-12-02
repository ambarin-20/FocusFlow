import 'dart:io';
import 'dart:typed_data';

Future<String?> saveAttachmentImpl({
  required Uint8List bytes,
  required String fileName,
  required String extension,
}) async {
  final safeName = fileName.replaceAll(RegExp(r'[^\w.\-()]'), '_');
  final file = File(
    '${Directory.systemTemp.path}${Platform.pathSeparator}$safeName',
  );
  await file.writeAsBytes(bytes, flush: true);
  return 'Saved to ${file.path}';
}
