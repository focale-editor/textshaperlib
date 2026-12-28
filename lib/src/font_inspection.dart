import 'dart:convert';
import 'dart:typed_data';

import 'package:textshaperlib/src/backend/native.dart' if (dart.library.js_interop) 'package:textshaperlib/src/backend/web.dart' as backend;
import 'package:textshaperlib/src/text_shaper.dart';
import 'package:textshaperlib/src/text_shaping_exception.dart';

/// OpenType design coordinates and the localized name reference from fvar.
typedef FontAxisInfo = ({String tag, int nameId, bool hidden, double minimum, double defaultValue, double maximum});

/// HarfBuzz metadata access without a paragraph or a persistent font handle.
abstract final class FontInspection {
  /// Returns Unicode scalars and nominal glyph IDs in scalar order.
  static Map<int, int> glyphMapping(Uint8List font, {int faceIndex = 0}) {
    final List<int> values = _read(font, faceIndex, 0).cast<int>();
    return Map.unmodifiable({for (int i = 0; i < values.length; i += 2) values[i]: values[i + 1]});
  }

  /// Reads axis records, including hidden axes, from a complete or compact face.
  static List<FontAxisInfo> axes(Uint8List font, {int faceIndex = 0}) => List.unmodifiable(
    _read(font, faceIndex, 1).map((value) {
      final List<num> fields = (value as List).cast<num>();
      final int tag = fields[0].toInt();
      return (
        tag: String.fromCharCodes([for (int shift = 24; shift >= 0; shift -= 8) (tag >>> shift) & 255]),
        nameId: fields[1].toInt(),
        hidden: fields[2].toInt().isOdd,
        minimum: fields[3].toDouble(),
        defaultValue: fields[4].toDouble(),
        maximum: fields[5].toDouble(),
      );
    }),
  );

  /// Returns horizontal advances in design units at the default instance.
  static List<int> horizontalAdvances(Uint8List font, {int faceIndex = 0}) => List.unmodifiable(_read(font, faceIndex, 2).cast<int>());

  /// Queries GSUB lookups in order, preserving each alternate's one-based selector.
  static List<List<int>> glyphAlternates(Uint8List font, {required int glyph, required List<int> lookups, int faceIndex = 0}) =>
      List.unmodifiable(_read(font, faceIndex, 3, glyph: glyph, lookups: lookups).map((row) => List<int>.unmodifiable(row as List)));

  /// Checks the ABI range before narrowing any index to a native integer.
  static List<Object?> _read(Uint8List font, int face, int operation, {int glyph = 0, List<int> lookups = const []}) {
    if (font.isEmpty ||
        font.length > TextShaperLib.maximumFontBytes ||
        face < 0 ||
        face > 65535 ||
        glyph < 0 ||
        glyph > 65535 ||
        lookups.length > 512 ||
        lookups.any((index) => index < 0 || index > 65535)) {
      throw const TextShapingException('limits');
    }
    final Object? data = jsonDecode(backend.inspect(font, face, operation, glyph, Uint16List.fromList(lookups)));
    if (data is! List<Object?>) {
      throw const TextShapingException('font');
    }
    return data;
  }
}
