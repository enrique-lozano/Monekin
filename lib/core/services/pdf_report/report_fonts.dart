import 'dart:io';

import 'package:flutter/foundation.dart' show ByteData, Uint8List;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart' show TtfParser;
import 'package:pdf/widgets.dart' as pw;

/// Scripts too large to ship with the app, downloaded the first time a report
/// needs them
enum _ExtraScript {
  chineseSimplified(
    'NotoSansSC-Regular',
    'https://fonts.gstatic.com/s/notosanssc/v37/k3kCo84MPvpLmixcA63oeAL7Iqp5IZJF9bmaG9_FnYxNbPzS5HE.ttf',
  ),
  chineseTraditional(
    'NotoSansTC-Regular',
    'https://fonts.gstatic.com/s/notosanstc/v36/-nFuOG829Oofr2wohFbTp9ifNAn722rq0MXz76Cy_CpOtma3uNQ.ttf',
  ),
  korean(
    'NotoSansKR-Regular',
    'https://fonts.gstatic.com/s/notosanskr/v36/PbyxFmXiEBPT4ITbgNA5Cgms3VYcOA-vvnIzzuoyeLTq8H4hfeE.ttf',
  );

  const _ExtraScript(this.fileName, this.url);

  final String fileName;
  final String url;
}

/// The text needs a font that could not be downloaded
class ReportFontUnavailableException implements Exception {}

class ReportFonts {
  ReportFonts._(this.regular, this.bold, this.fallback, this._glyphs);

  final pw.Font regular;
  final pw.Font bold;
  final List<pw.Font> fallback;

  /// Code points that at least one of the fonts can draw
  final Set<int> _glyphs;

  static final _han = RegExp(r'[\u2E80-\u9FFF\uF900-\uFAFF\uFF00-\uFFEF]');
  static final _hangul = RegExp(r'[\u1100-\u11FF\u3130-\u318F\uAC00-\uD7AF]');

  /// Loads the fonts able to draw [text]
  static Future<ReportFonts> load({
    required String text,
    bool traditionalChinese = false,
  }) async {
    Future<ByteData> asset(String name) =>
        rootBundle.load('assets/fonts/$name.ttf');

    final data = [
      await asset('Nunito/Nunito-Regular'),
      await asset('Nunito/Nunito-Bold'),
      await asset('Cairo/Cairo-Regular'),
      await asset('Exo_2/Exo2-Regular'),
      await asset('Jost/Jost-Regular'),
      if (_han.hasMatch(text))
        await _download(
          traditionalChinese
              ? _ExtraScript.chineseTraditional
              : _ExtraScript.chineseSimplified,
        ),
      if (_hangul.hasMatch(text)) await _download(_ExtraScript.korean),
    ];

    return ReportFonts._(
      pw.Font.ttf(data[0]),
      pw.Font.ttf(data[1]),
      data.skip(2).map(pw.Font.ttf).toList(),
      {for (final font in data) ...TtfParser(font).charToGlyphIndexMap.keys},
    );
  }

  /// Removes the characters that none of the fonts can draw, such as emojis
  String clean(String text) {
    // Some locales format numbers and dates with a narrow no-break space
    final normalized = text.replaceAll('\u202F', '\u00A0');

    return String.fromCharCodes(
      normalized.runes.where((rune) => rune == 0x0A || _glyphs.contains(rune)),
    ).trim();
  }

  static Future<ByteData> _download(_ExtraScript script) async {
    final directory = await getApplicationSupportDirectory();
    final file = File(
      path.join(directory.path, 'report_fonts', '${script.fileName}.ttf'),
    );

    if (await file.exists()) {
      return ByteData.sublistView(await file.readAsBytes());
    }

    final Uint8List bytes;

    try {
      final response = await http
          .get(Uri.parse(script.url))
          .timeout(const Duration(seconds: 60));

      if (response.statusCode != 200) throw ReportFontUnavailableException();
      bytes = response.bodyBytes;
    } catch (_) {
      throw ReportFontUnavailableException();
    }

    await file.parent.create(recursive: true);

    // Written aside first, so an interrupted write is not taken as the font
    final partial = File('${file.path}.part');
    await partial.writeAsBytes(bytes, flush: true);
    await partial.rename(file.path);

    return ByteData.sublistView(bytes);
  }
}
