import 'package:cueo/voice_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const script = 'Every player has a story. [pause and smile]\n\n'
      'Every game should count, and great moments deserve to be remembered.\n\n'
      'Import your own script to begin recording.';

  String at(VoiceTracker tracker) =>
      tracker.finished ? '<end>' : tracker.map.tokens[tracker.token].norm;

  test('notes in brackets are shown but never expected', () {
    final map = ScriptMap(script);
    expect(map.cues, hasLength(1));
    expect(script.substring(map.cues.single.$1, map.cues.single.$2),
        '[pause and smile]');
    expect(map.spokenCount, 23);
    expect(map.tokens.where((t) => t.paragraphStart), hasLength(3));
  });

  test('follows a growing transcript word by word', () {
    final tracker = VoiceTracker(ScriptMap(script));
    expect(tracker.hear('every'), isTrue);
    expect(at(tracker), 'player');
    tracker.hear('every player has');
    expect(at(tracker), 'a');
    // The same partial result again changes nothing.
    expect(tracker.hear('every player has'), isFalse);
    tracker.hear('every player has a story');
    // The note is skipped: the next spoken word is in the next paragraph.
    expect(at(tracker), 'every');
  });

  test('tolerates misheard and partly recognised words', () {
    final tracker = VoiceTracker(ScriptMap(script));
    tracker.hear('every prayer has a storey');
    expect(at(tracker), 'every');
    tracker.hear('every game should');
    tracker.hear('every game should count and grate moment');
    expect(at(tracker), 'deserve');
  });

  test('does not jump to the same phrase later in the script', () {
    final tracker = VoiceTracker(ScriptMap(script));
    tracker.hear('every player');
    expect(at(tracker), 'has');
    // "every" also opens the second paragraph; one word is not enough.
    expect(tracker.hear('every'), isFalse);
    expect(at(tracker), 'has');
  });

  test('ignores chatter that is not in the script', () {
    final tracker = VoiceTracker(ScriptMap(script));
    tracker.hear('every player has');
    expect(tracker.hear('sorry let me check the microphone'), isFalse);
    expect(at(tracker), 'a');
  });

  test('catches up when the reader skips ahead', () {
    final tracker = VoiceTracker(ScriptMap(script));
    tracker.hear('every player');
    tracker.hear('great moments deserve');
    expect(at(tracker), 'to');
  });

  test('continues after the recogniser restarts and reaches the end', () {
    final tracker = VoiceTracker(ScriptMap(script));
    tracker.seek(tracker.map.tokenAt(script.indexOf('Import')));
    tracker.hear('import your own');
    // A new session starts its transcript from nothing.
    tracker.hear('script to begin recording');
    expect(tracker.finished, isTrue);
    expect(tracker.hear('recording'), isFalse);
  });

  test('works with accented and non-Latin words', () {
    final tracker = VoiceTracker(ScriptMap('Café olé, नमस्ते दोस्तों. Fin.'));
    tracker.hear('cafe ole');
    tracker.hear('नमस्ते दोस्तों');
    expect(at(tracker), 'fin');
  });

  test('numbers, hyphens and symbols match however they are written', () {
    final tracker = VoiceTracker(ScriptMap(
        'We grew 25 percent in twenty-one well-known markets, R&D included. Next.'));
    tracker.hear('we grew twenty five % in 21 well known markets');
    expect(at(tracker), 'rd');
    tracker.hear('markets R and D included');
    expect(at(tracker), 'next');
  });

  test('finds the reader again after a long jump or going back', () {
    final lines = [
      for (var i = 0; i < 30; i++) 'Filler sentence number $i keeps going.',
      'The quarterly results were better than anyone expected.',
      'Last line here.'
    ];
    final text = lines.join(' ');
    final tracker = VoiceTracker(ScriptMap(text));
    tracker.hear('filler sentence number');
    // Two matching words are not enough to leap across the script.
    expect(tracker.hear('better than'), isFalse);
    expect(tracker.hear('the quarterly results were better than'), isTrue);
    expect(at(tracker), 'anyone');
    // The reader starts the whole script again.
    expect(tracker.hear('filler sentence number zero keeps going'), isTrue);
    expect(tracker.token, lessThan(8));
  });

  test('paragraph skipping', () {
    final map = ScriptMap(script);
    final second = map.tokenAt(script.indexOf('Every game'));
    final third = map.tokenAt(script.indexOf('Import'));
    expect(map.paragraphFrom(0, 1), second);
    expect(map.paragraphFrom(second + 2, 1), third);
    expect(map.paragraphFrom(second + 2, -1), second);
    expect(map.paragraphFrom(second, -1), 0);
  });
}
