import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:michelin_passport/data/repositories/image_type.dart';

Uint8List b(List<int> head) =>
    Uint8List.fromList([...head, ...List.filled(16, 0)]);

void main() {
  test('JPEG, PNG, WebP and HEIC are read from their bytes', () {
    expect(sniffImage(b([0xFF, 0xD8, 0xFF, 0xE0]))!.contentType, 'image/jpeg');
    expect(
      sniffImage(
        b([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
      )!.extension,
      'png',
    );
    expect(
      sniffImage(
        b([...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits]),
      )!.contentType,
      'image/webp',
    );
    expect(
      sniffImage(b([0, 0, 0, 24, ...'ftypheic'.codeUnits]))!.contentType,
      'image/heic',
    );
    expect(
      sniffImage(b([0, 0, 0, 24, ...'ftypmif1'.codeUnits]))!.extension,
      'heic',
    );
  });

  test('anything else is refused, whatever its name says', () {
    expect(sniffImage(b('<svg onload=alert(1)>'.codeUnits)), isNull);
    expect(sniffImage(b('<html>'.codeUnits)), isNull);
    expect(
      sniffImage(b([0, 0, 0, 24, ...'ftypisom'.codeUnits])),
      isNull,
    ); // mp4
    expect(sniffImage(Uint8List(0)), isNull);
    expect(
      () => requireImage(b('%PDF-1.7'.codeUnits)),
      throwsA(isA<NotAnImageException>()),
    );
  });
}
