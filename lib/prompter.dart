import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'models.dart';
import 'theme.dart';
import 'voice_tracker.dart';

/// Drives the script: where the reader is, and how the text moves there.
///
/// Voice mode follows [hear]; auto mode scrolls at [wpm]; manual mode only
/// tracks where the user has scrolled to.
class PrompterController extends ChangeNotifier {
  PrompterController() {
    _ticker = Ticker(_tick);
    scroll.addListener(_scrolled);
  }

  /// The line being read sits this far down the reader.
  static const readingLine = .3;

  final scroll = ScrollController();
  final paragraphKey = GlobalKey();
  late final Ticker _ticker;

  ScriptMap map = ScriptMap('');
  late VoiceTracker _tracker = VoiceTracker(map);
  ScrollMode _mode = ScrollMode.auto;
  double wpm = 130;
  bool running = false, finished = false;
  bool _touching = false;
  Duration _last = Duration.zero;

  /// Token index of the word or line being read.
  int word = 0;

  /// Voice follow: the word the recogniser has confirmed, the reader's pace
  /// in words a second, and how far the highlight has run ahead on its own.
  int _target = 0;
  double _rate = 2.4, _steps = 0;
  int _lead = 0;
  Duration _heardAt = const Duration(days: -1);

  /// Time spent reading since the last restart, and the words read in it.
  final active = Stopwatch();
  int _countedFrom = 0;

  /// Called once when the end of the script is reached while running.
  VoidCallback? onFinished;

  ScrollMode get mode => _mode;
  set mode(ScrollMode value) {
    if (_mode == value) return;
    _mode = value;
    _sync();
    notifyListeners();
  }

  bool get isEmpty => map.spokenCount == 0;

  double get progress => isEmpty
      ? 0
      : (map.spokenBefore(word) / map.spokenCount).clamp(0.0, 1.0).toDouble();

  int get wordsRead => math.max(0, map.spokenBefore(word) - _countedFrom);

  /// Reading pace since the last restart, once there is enough to measure.
  double? get pace {
    final seconds = active.elapsedMilliseconds / 1000;
    if (seconds < 5 || wordsRead < 8) return null;
    return wordsRead * 60 / seconds;
  }

  void load(String text) {
    if (text == map.text) return;
    pause();
    map = ScriptMap(text);
    _tracker = VoiceTracker(map);
    restart();
  }

  void start() {
    if (isEmpty || running) return;
    if (finished) restart();
    _sync();
    _heardAt = const Duration(days: -1);
    running = true;
    active.start();
    _last = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
    notifyListeners();
  }

  void pause() {
    if (!running) return;
    running = false;
    active.stop();
    _ticker.stop();
    notifyListeners();
  }

  void toggle() => running ? pause() : start();

  void restart() {
    word = 0;
    finished = false;
    _countedFrom = 0;
    _sync();
    active.reset();
    if (scroll.hasClients) scroll.jumpTo(0);
    notifyListeners();
  }

  /// Jumps to the next (1) or previous (-1) paragraph.
  void skip(int step) {
    if (map.tokens.isEmpty) return;
    final target =
        map.paragraphFrom(word.clamp(0, map.tokens.length - 1), step);
    final before = map.spokenBefore(word);
    word = target;
    finished = false;
    _sync();
    // Skipped words are not words read.
    _countedFrom += map.spokenBefore(target) - before;
    final offset = _offsetOf(target);
    if (offset != null && scroll.hasClients) scroll.jumpTo(offset);
    notifyListeners();
  }

  /// Feeds speech recognition text while following the reader's voice.
  void hear(String transcript) {
    if (!running || _mode != ScrollMode.voice || _touching) return;
    final before = _target;
    if (!_tracker.hear(transcript)) return;
    _target = _tracker.token;
    // Learn the reader's pace from how far each result moved.
    final seconds = (_last - _heardAt).inMicroseconds / 1000000;
    final words = map.spokenBefore(_target) - map.spokenBefore(before);
    if (words > 0 && seconds > .15 && seconds < 3) {
      _rate = .7 * _rate + .3 * (words / seconds).clamp(1.0, 5.0);
    }
    _heardAt = _last;
    if (_target < word || _target - word > 12 || _tracker.finished) {
      // A jump back, a long jump or the end: go there at once.
      word = _target;
      _lead = 0;
      notifyListeners();
    }
    if (_tracker.finished) _finish();
  }

  /// The spoken token after [token], or one past the end.
  int _after(int token) {
    final index = map.spokenBefore(token + 1);
    return index < map.spoken.length ? map.spoken[index] : map.tokens.length;
  }

  /// True when the words before [token] end a phrase, where readers pause.
  bool _phraseEnds(int token) {
    final index = map.spokenBefore(token) - 1;
    if (index < 0) return true;
    final end = map.tokens[map.spoken[index]].end;
    return end > 0 && '.!?,;:…'.contains(map.text[end - 1]);
  }

  /// Moves the highlight one word at a time: quickly up to the last word
  /// recognised, then up to two words further at the reader's own pace,
  /// because recognisers report each word a moment after it is said.
  void _follow(double dt) {
    final before = word;
    if (word < _target) {
      _steps += dt * math.max(14.0, _rate * 3);
      while (_steps >= 1 && word < _target) {
        word = math.min(_target, _after(word));
        _steps -= 1;
      }
      _lead = 0;
    } else {
      if (word == _target) _lead = 0;
      final quiet = (_last - _heardAt).inMicroseconds / 1000000;
      if (quiet < 1.2 &&
          _lead < 2 &&
          word < map.tokens.length &&
          !_phraseEnds(word)) {
        _steps += dt * _rate;
        if (_steps >= 1) {
          word = _after(word);
          _lead++;
          _steps = 0;
        }
      } else if (quiet > 2.5 && word > _target) {
        // The guess ran ahead and nothing confirmed it.
        word = _target;
        _lead = 0;
      }
    }
    if (word != before) notifyListeners();
  }

  /// The user put a finger on the script, or lifted it.
  void touch(bool down) {
    _touching = down;
    if (!down) _sync();
  }

  /// Makes the tracker and the highlight agree on [word].
  void _sync() {
    _tracker.seek(word);
    _target = word;
    _lead = 0;
    _steps = 0;
  }

  RenderParagraph? get _paragraph {
    final object = paragraphKey.currentContext?.findRenderObject();
    return object is RenderParagraph && object.hasSize ? object : null;
  }

  double get _limit => scroll.position.maxScrollExtent;

  double? _offsetOf(int token) {
    final paragraph = _paragraph;
    if (paragraph == null || !scroll.hasClients) return null;
    if (token >= map.tokens.length) return _limit;
    final caret = paragraph.getOffsetForCaret(
        TextPosition(offset: map.tokens[token].start), Rect.zero);
    return caret.dy.clamp(0.0, _limit).toDouble();
  }

  void _finish() {
    if (finished) return;
    finished = true;
    final wasRunning = running;
    pause();
    notifyListeners();
    if (wasRunning) onFinished?.call();
  }

  void _tick(Duration elapsed) {
    final dt =
        math.min(.1, (elapsed - _last).inMicroseconds / 1000000).toDouble();
    _last = elapsed;
    final paragraph = _paragraph;
    if (!running || _touching || paragraph == null || !scroll.hasClients) {
      return;
    }
    if (_mode == ScrollMode.auto) {
      if (_limit <= 0 || scroll.offset >= _limit - .5) {
        word = map.tokens.length;
        _finish();
        return;
      }
      // Spread the height of the text over the time it takes to read it.
      final seconds = math.max(1.0, map.spokenCount * 60 / wpm);
      scroll.jumpTo(math.min(
          _limit, scroll.offset + paragraph.size.height / seconds * dt));
    } else if (_mode == ScrollMode.voice) {
      _follow(dt);
      final target = _offsetOf(word);
      if (target == null) return;
      final gap = target - scroll.offset;
      if (gap.abs() < .5) return;
      // Ease toward the spoken line; faster when further behind.
      scroll.jumpTo(scroll.offset + gap * (1 - math.exp(-dt * 6)));
    }
  }

  void _scrolled() {
    // In voice mode the position comes from speech unless the user drags.
    if (_mode == ScrollMode.voice && running && !_touching) return;
    final paragraph = _paragraph;
    if (paragraph == null || map.tokens.isEmpty) return;
    final position =
        paragraph.getPositionForOffset(Offset(0, scroll.offset + 2));
    final atEnd = _limit > 0 && scroll.offset >= _limit - .5;
    final next = atEnd && _mode == ScrollMode.manual
        ? map.tokens.length
        : map.tokenAt(position.offset);
    if (next == word) return;
    word = next;
    if (_touching) _sync();
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    scroll.dispose();
    super.dispose();
  }
}

/// The scrolling script with the read part dimmed and the current word lit.
class PrompterView extends StatelessWidget {
  const PrompterView(
      {super.key,
      required this.controller,
      required this.fontSize,
      required this.lineHeight,
      this.mirror = false});
  final PrompterController controller;
  final double fontSize, lineHeight;
  final bool mirror;

  static const _read = Color(0x73ffffff);
  static const _cue = Color(0xffffc978);
  static const _readCue = Color(0x73ffc978);

  List<TextSpan> _spans() {
    final map = controller.map;
    final text = map.text;
    final tokens = map.tokens;
    final word = controller.word;
    final highlight = controller.mode == ScrollMode.voice &&
        controller.running &&
        word < tokens.length;
    final currentStart =
        word >= tokens.length ? text.length : tokens[word].start;
    final currentEnd = highlight ? tokens[word].end : currentStart;
    final cuts = <int>{0, currentStart, currentEnd, text.length};
    for (final (start, end) in map.cues) {
      cuts
        ..add(start)
        ..add(end);
    }
    final edges = cuts.toList()..sort();
    var cue = 0;
    final spans = <TextSpan>[];
    for (var i = 0; i + 1 < edges.length; i++) {
      final from = edges[i], to = edges[i + 1];
      while (cue < map.cues.length && map.cues[cue].$2 <= from) {
        cue++;
      }
      final isCue = cue < map.cues.length && map.cues[cue].$1 <= from;
      final read = to <= currentStart;
      final current = highlight && from >= currentStart && to <= currentEnd;
      spans.add(TextSpan(
          text: text.substring(from, to),
          style: isCue
              ? TextStyle(
                  color: read ? _readCue : _cue, fontStyle: FontStyle.italic)
              : current
                  ? const TextStyle(
                      color: cueNight, backgroundColor: cueSky, shadows: [])
                  : read
                      ? const TextStyle(color: _read)
                      : null));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final line = fontSize * lineHeight;
        final top = math.max(
            8.0, box.maxHeight * PrompterController.readingLine - line / 2);
        final bottom = math.max(8.0, box.maxHeight - top - line);
        return Stack(children: [
          Positioned.fill(
              child: Listener(
                  onPointerDown: (_) => controller.touch(true),
                  onPointerUp: (_) => controller.touch(false),
                  onPointerCancel: (_) => controller.touch(false),
                  child: Transform.flip(
                      flipX: mirror,
                      child: SingleChildScrollView(
                          controller: controller.scroll,
                          physics: const ClampingScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(22, top, 16, bottom),
                          child: SizedBox(
                              width: double.infinity,
                              child: ListenableBuilder(
                                  listenable: controller,
                                  builder: (context, _) => controller.isEmpty
                                      ? Text(
                                          'This script is empty. Open Scripts to write or import one.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                              fontSize: math.min(fontSize, 20),
                                              color: Colors.white70))
                                      : RichText(
                                          key: controller.paragraphKey,
                                          textAlign: TextAlign.center,
                                          text: TextSpan(
                                              style: TextStyle(
                                                  fontSize: fontSize,
                                                  height: lineHeight,
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                  shadows: const [Shadow(color: Colors.black, blurRadius: 4, offset: Offset(0, 1))]),
                                              children: _spans())))))))),
          // Marks the line to read; the script moves under it.
          Positioned(
              left: 5,
              top: top + line / 2 - 7,
              child: const IgnorePointer(
                  child:
                      Icon(Icons.play_arrow_rounded, size: 14, color: cueSky))),
        ]);
      });
}
