import 'package:d_write_lab/logic/dictation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Dettatura', () {
    test('i parziali si sostituiscono, il finale si fissa', () {
      final i = DictationInserter('', 0);
      i.apply('ciao');
      i.apply('ciao come');
      expect(i.apply('ciao come stai', isFinal: true), 'Ciao come stai');
      expect(i.cursor, 'Ciao come stai'.length);
      expect(i.apply('bene grazie', isFinal: true), 'Ciao come stai bene grazie');
    });

    test('maiuscola dopo il punto e spazi in mezzo al testo', () {
      final i = DictationInserter('Prima.Dopo', 6);
      expect(i.apply('in mezzo', isFinal: true), 'Prima. In mezzo Dopo');
    });

    test('nessuno spazio doppio e niente spazio prima della punteggiatura', () {
      final i = DictationInserter('ciao , ok', 5);
      expect(i.apply('mondo', isFinal: true), 'ciao mondo, ok');
    });

    test('comandi vocali', () {
      final i = DictationInserter('Lista:', 6);
      expect(i.apply('nuovo paragrafo latte a capo pane', isFinal: true), 'Lista:\n\nLatte\nPane');
      expect(applyVoiceCommands('A Capo'), '\n');
    });

    test('risultato vuoto toglie il parziale', () {
      final i = DictationInserter('abc', 3);
      i.apply('qualcosa');
      expect(i.apply(''), 'abc');
      expect(i.cursor, 3);
    });

    test('commit senza finale tiene il testo parziale', () {
      final i = DictationInserter('', 0);
      i.apply('prima frase');
      i.commit();
      expect(i.apply('seconda', isFinal: true), 'Prima frase seconda');
    });

    test('cursore fuori dal testo viene limitato', () {
      final i = DictationInserter('ab', 99);
      expect(i.apply('c', isFinal: true), 'ab c');
    });
  });
}
