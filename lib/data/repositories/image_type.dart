import 'dart:typed_data';

/// What a photo's own bytes say it is: the Storage content type and file
/// extension to upload it under.
class SniffedImage {
  const SniffedImage(this.contentType, this.extension);
  final String contentType;
  final String extension;
}

/// Thrown when bytes picked as a photo are not a JPEG, PNG, WebP or HEIC
/// image, before anything is uploaded.
class NotAnImageException implements Exception {
  const NotAnImageException();
  @override
  String toString() => 'This file is not a photo we can use.';
}

const _heifBrands = {
  'heic',
  'heix',
  'hevc',
  'hevx',
  'heim',
  'heis',
  'mif1',
  'msf1',
};

/// Reads the first bytes of [bytes] (the file's magic number) and returns
/// its real type, or null when it is none of the image types the photo
/// buckets accept. Storage checks only the content type a client declares,
/// so visit, attendance and avatar uploads take it from the bytes rather
/// than the file name (security check 2026-11-30). Venue photos already
/// decode and re-encode in prepareVenuePhoto.
SniffedImage? sniffImage(Uint8List bytes) {
  bool at(int offset, List<int> sig) {
    if (bytes.length < offset + sig.length) return false;
    for (var i = 0; i < sig.length; i++) {
      if (bytes[offset + i] != sig[i]) return false;
    }
    return true;
  }

  if (at(0, const [0xFF, 0xD8, 0xFF])) {
    return const SniffedImage('image/jpeg', 'jpg');
  }
  if (at(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    return const SniffedImage('image/png', 'png');
  }
  if (at(0, 'RIFF'.codeUnits) && at(8, 'WEBP'.codeUnits)) {
    return const SniffedImage('image/webp', 'webp');
  }
  if (at(4, 'ftyp'.codeUnits) && bytes.length >= 12) {
    final brand = String.fromCharCodes(bytes.sublist(8, 12));
    if (_heifBrands.contains(brand)) {
      return const SniffedImage('image/heic', 'heic');
    }
  }
  return null;
}

/// [sniffImage], throwing [NotAnImageException] instead of returning null.
SniffedImage requireImage(Uint8List bytes) =>
    sniffImage(bytes) ?? (throw const NotAnImageException());
