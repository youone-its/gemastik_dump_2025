import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'file_saver_mobile.dart'
    if (dart.library.html) 'file_saver_web.dart';

Future<void> saveFile(Uint8List bytes, String filename) async {
  return saveFileImpl(bytes, filename);
}
