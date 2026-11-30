/// Inserisce nel testo le parole dettate, nel punto del cursore.
///
/// Il riconoscimento vocale manda prima risultati parziali (che cambiano mentre
/// parli) e poi uno finale. Il segmento parziale viene sostituito a ogni
/// aggiornamento; con il risultato finale il segmento si "fissa" e la frase
/// successiva continua da lì.
class DictationInserter {
  DictationInserter(this.text, int cursor) : anchor = cursor.clamp(0, text.length);

  String text;

  /// Dove inizia il segmento in corso.
  int anchor;

  /// Lunghezza del segmento in corso (spazi aggiunti compresi).
  int segLen = 0;

  int get cursor => anchor + segLen;

  /// Applica un risultato. Restituisce il nuovo testo; il cursore è [cursor].
  String apply(String words, {bool isFinal = false}) {
    final seg = _format(words);
    text = text.replaceRange(anchor, anchor + segLen, seg);
    segLen = seg.length;
    if (isFinal) commit();
    return text;
  }

  /// Fissa il segmento in corso (es. la sessione si è chiusa senza risultato finale).
  void commit() {
    anchor += segLen;
    segLen = 0;
  }

  String _format(String words) {
    var w = applyVoiceCommands(words);
    // Tolgo solo gli spazi, non gli "a capo" prodotti dai comandi.
    w = w.replaceAll(RegExp(r'^[ \t]+|[ \t]+$'), '');
    if (w.trim().isEmpty) return '';

    final before = text.substring(0, anchor);
    final after = text.substring(anchor + segLen);

    if (_startsSentence(before)) w = _capitalizeFirst(w);
    w = _capitalizeAfterBreaks(w);

    final needsPrefix = before.isNotEmpty &&
        !RegExp(r'\s$').hasMatch(before) &&
        !w.startsWith('\n');
    final needsSuffix = after.isNotEmpty &&
        !RegExp(r'^[\s.,;:!?)\]]').hasMatch(after) &&
        !w.endsWith('\n');
    return '${needsPrefix ? ' ' : ''}$w${needsSuffix ? ' ' : ''}';
  }
}

bool _startsSentence(String before) {
  final t = before.replaceAll(RegExp(r'[ \t]+$'), '');
  if (t.isEmpty || t.endsWith('\n')) return true;
  return RegExp(r'[.!?…]$').hasMatch(t);
}

String _capitalizeFirst(String s) {
  final m = RegExp(r'\p{L}', unicode: true).firstMatch(s);
  if (m == null) return s;
  return s.replaceRange(m.start, m.end, m.group(0)!.toUpperCase());
}

String _capitalizeAfterBreaks(String s) => s.replaceAllMapped(
      RegExp(r'(\n[ \t]*)(\p{L})', unicode: true),
      (m) => '${m.group(1)}${m.group(2)!.toUpperCase()}',
    );

/// Comandi vocali: «nuovo paragrafo» e «a capo».
String applyVoiceCommands(String words) => words
    .replaceAll(RegExp(r'[ \t]*\bnuovo paragrafo\b[ \t]*', caseSensitive: false), '\n\n')
    .replaceAll(RegExp(r'[ \t]*\ba capo\b[ \t]*', caseSensitive: false), '\n');
