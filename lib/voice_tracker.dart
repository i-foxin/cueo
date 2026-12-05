import 'dart:math' as math;

/// One whitespace-separated piece of the script.
class ScriptToken {
  const ScriptToken(
      this.start, this.end, this.norm, this.spoken, this.paragraphStart);

  /// Character range in the script text.
  final int start, end;

  /// Lower-case letters and digits only, used for matching speech.
  final String norm;

  /// False for stage directions in [brackets] and bare punctuation.
  final bool spoken;
  final bool paragraphStart;
}

final _strip = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);
final _piece = RegExp(r'\S+');

String normalizeWord(String word) => word.toLowerCase().replaceAll(_strip, '');

/// The script split into tokens, with [bracketed cues] kept out of the words
/// the reader is expected to say.
class ScriptMap {
  ScriptMap(this.text) {
    var cueStart = -1;
    var previousEnd = 0;
    for (final match in _piece.allMatches(text)) {
      final raw = match[0]!;
      final newParagraph = tokens.isEmpty ||
          text.substring(previousEnd, match.start).contains('\n');
      previousEnd = match.end;
      var isCue = cueStart >= 0;
      if (!isCue) {
        final open = raw.indexOf('[');
        if (open >= 0 && text.indexOf(']', match.start + open) >= 0) {
          cueStart = match.start + open;
          isCue = true;
        }
      }
      if (isCue) {
        final close = text.indexOf(']', math.max(cueStart, match.start));
        if (close >= 0 && close < match.end) {
          cues.add((cueStart, close + 1));
          cueStart = -1;
        }
      }
      final norm = isCue ? '' : normalizeWord(raw);
      if (norm.isNotEmpty) spoken.add(tokens.length);
      tokens.add(ScriptToken(
          match.start, match.end, norm, norm.isNotEmpty, newParagraph));
    }
  }

  final String text;
  final tokens = <ScriptToken>[];

  /// Indices into [tokens] of the words that are read aloud.
  final spoken = <int>[];

  /// Character ranges of stage directions.
  final cues = <(int, int)>[];

  int get spokenCount => spoken.length;

  /// The token at or after a character offset.
  int tokenAt(int offset) {
    var low = 0, high = tokens.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (tokens[mid].end <= offset) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  /// How many spoken words come before a token.
  int spokenBefore(int token) {
    var low = 0, high = spoken.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (spoken[mid] < token) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  /// The start of the paragraph after ([step] = 1) or before (-1) a token.
  int paragraphFrom(int token, int step) {
    if (tokens.isEmpty) return 0;
    var index = token.clamp(0, tokens.length - 1);
    if (step > 0) {
      for (index++; index < tokens.length; index++) {
        if (tokens[index].paragraphStart) return index;
      }
      return tokens.length - 1;
    }
    // Back to this paragraph's start, or the previous one when already there.
    while (index > 0 && !tokens[index].paragraphStart) {
      index--;
    }
    if (index == token && index > 0) {
      index--;
      while (index > 0 && !tokens[index].paragraphStart) {
        index--;
      }
    }
    return index;
  }
}

const _ones = [
  'zero',
  'one',
  'two',
  'three',
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
  'ten',
  'eleven',
  'twelve',
  'thirteen',
  'fourteen',
  'fifteen',
  'sixteen',
  'seventeen',
  'eighteen',
  'nineteen'
];
const _tens = [
  '',
  '',
  'twenty',
  'thirty',
  'forty',
  'fifty',
  'sixty',
  'seventy',
  'eighty',
  'ninety'
];
final _joiner = RegExp(r'[-–—/]+');
final _digits = RegExp(r'^\d{1,2}$');

/// The words a reader says for one written piece: "well-known" is two words,
/// "25" is "twenty five", "&" is "and". Script and speech go through the same
/// rule, so a recogniser that writes "25" still matches "twenty-five".
List<String> spokenForms(String raw) {
  final out = <String>[];
  for (var part in raw.split(_joiner)) {
    part = part.replaceAll('&', ' and ').replaceAll('%', ' percent ');
    for (final piece in part.split(' ')) {
      final word = normalizeWord(piece);
      if (word.isEmpty) continue;
      if (_digits.hasMatch(word)) {
        final n = int.parse(word);
        if (n < 20) {
          out.add(_ones[n]);
        } else {
          out.add(_tens[n ~/ 10]);
          if (n % 10 > 0) out.add(_ones[n % 10]);
        }
      } else {
        out.add(word);
      }
    }
  }
  return out;
}

/// Follows a reader through a script from speech recognition text.
///
/// Recognisers return a growing, sometimes revised transcript. Its last few
/// words are aligned with the script around the current position, so the
/// tracker tolerates misheard words, skipped words and small ad-libs. One
/// word moves it only to the word it expects next; a jump needs a phrase, and
/// a long jump or a jump backwards needs a longer one.
class VoiceTracker {
  VoiceTracker(this.map) {
    for (final index in map.spoken) {
      final token = map.tokens[index];
      for (final word
          in spokenForms(map.text.substring(token.start, token.end))) {
        _words.add(word);
        _tokenOf.add(index);
      }
    }
  }
  final ScriptMap map;

  static const _tail = 6;
  static const _behind = 4;
  static const _ahead = 30;

  /// Every word the reader says, and the script token each belongs to.
  final _words = <String>[];
  final _tokenOf = <int>[];

  /// Index into [_words] of the next word expected.
  int _next = 0;

  bool get finished => _next >= _words.length;

  /// Token index of the next word expected, or one past the end.
  int get token => finished ? map.tokens.length : _tokenOf[_next];

  void seek(int token) {
    var low = 0, high = _tokenOf.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (_tokenOf[mid] < token) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    _next = low;
  }

  /// Feeds the latest transcript. Returns true when the position changed.
  bool hear(String transcript) {
    if (_words.isEmpty) return false;
    final heard = [
      for (final piece in _piece.allMatches(transcript))
        ...spokenForms(piece[0]!)
    ];
    if (heard.isEmpty) return false;
    final tail = math.min(_tail, heard.length);
    final last = heard.length - 1;

    int score(int end) {
      var total = 1;
      for (var back = 1; back < tail && end - back >= 0; back++) {
        if (_alike(heard[last - back], _words[end - back])) total++;
      }
      return total;
    }

    // Near the reader: the newest word must sit on a script word.
    final from = math.max(0, _next - _behind);
    final to = math.min(_words.length - 1, _next + _ahead);
    var best = -1, bestScore = 0, bestDistance = 1 << 30;
    for (var end = from; end <= to; end++) {
      if (!_alike(heard[last], _words[end])) continue;
      final total = score(end);
      final distance = (end - (_next - 1)).abs();
      if (total == 1 && (end < _next - 1 || end > _next + 1)) continue;
      if (total == 1 && end == _next + 1 && _words[end].length < 4) continue;
      if (distance > 8 && total < 3) continue;
      if (total > bestScore ||
          (total == bestScore && distance < bestDistance)) {
        best = end;
        bestScore = total;
        bestDistance = distance;
      }
    }
    if (best >= _next) {
      _next = best + 1;
      return true;
    }
    if (best >= 0 || tail < 4) return false;

    // Nothing nearby fits: the reader may have jumped. Look everywhere for a
    // phrase that matches almost word for word, and take the closest one.
    for (var end = 0; end < _words.length; end++) {
      if (end >= from && end <= to) continue;
      if (!_alike(heard[last], _words[end])) continue;
      final total = score(end);
      if (total < 4 || total < tail - 1) continue;
      final distance = (end - (_next - 1)).abs();
      if (total > bestScore ||
          (total == bestScore && distance < bestDistance)) {
        best = end;
        bestScore = total;
        bestDistance = distance;
      }
    }
    if (best < 0) return false;
    _next = best + 1;
    return true;
  }

  static bool _alike(String heard, String script) {
    if (heard == script) return true;
    final shorter = math.min(heard.length, script.length);
    if (shorter < 4) return false;
    if (heard.startsWith(script) || script.startsWith(heard)) return true;
    if (shorter < 5 || (heard.length - script.length).abs() > 2) return false;
    return _distance(heard, script) <= (shorter >= 8 ? 2 : 1);
  }

  static int _distance(String a, String b) {
    var previous = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final row = List<int>.filled(b.length + 1, i);
      for (var j = 1; j <= b.length; j++) {
        final swap = previous[j - 1] +
            (a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1);
        row[j] = math.min(swap, math.min(previous[j], row[j - 1]) + 1);
      }
      previous = row;
    }
    return previous[b.length];
  }
}
