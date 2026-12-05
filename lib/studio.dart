import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'adjust_panel.dart';
import 'app_model.dart';
import 'library_page.dart';
import 'models.dart';
import 'prompter.dart';
import 'scripts_page.dart';
import 'studio_dock.dart';
import 'take_actions.dart';
import 'take_store.dart';
import 'theme.dart';
import 'voice_follow.dart';

enum _Voice { off, starting, listening, unavailable }

typedef _CameraSetup = ({String quality, int fps, bool mic});

/// The app's home: camera studio, scripts and library behind one dock.
class Studio extends StatefulWidget {
  const Studio({super.key, required this.model});
  final AppModel model;
  @override
  State<Studio> createState() => _StudioState();
}

class _StudioState extends State<Studio> with WidgetsBindingObserver {
  AppModel get model => widget.model;
  Settings get s => model.settings;

  CameraController? camera;
  List<CameraDescription> cameras = [];
  int cameraIndex = 0;
  bool busy = false, ready = false, recording = false, paused = false;
  bool backgrounding = false, savingTake = false, restorePreview = false;
  bool rehearse = false, adjusting = false, expanded = false, hidden = false;
  bool dragging = false;
  int remaining = 0, generation = 0;

  /// 0 studio, 1 scripts, 2 library.
  int page = 1;
  Future<void>? captureOperation;
  String status = 'Camera is off';
  String? adjustedQuality;
  final watch = Stopwatch();

  final prompter = PrompterController();
  SpeechEngine? speech;
  _Voice voice = _Voice.off;
  bool voiceWarned = false;
  ScrollMode? appliedMode;

  /// The settings the open camera was created with.
  _CameraSetup? opened;

  /// A lower size the camera fell back to, until the user picks another.
  ResolutionPreset? fallbackQuality;
  Timer? reopen;

  bool get locked => recording || remaining > 0 || busy || backgrounding;
  _CameraSetup get wanted => (quality: s.quality, fps: s.fps, mic: s.mic);

  Future<void> _capture(Future<void> Function() action) async {
    if (captureOperation != null || backgrounding) return;
    final operation = action();
    captureOperation = operation;
    try {
      await operation;
    } finally {
      if (identical(captureOperation, operation)) captureOperation = null;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    prompter.onFinished = _promptFinished;
    model.addListener(_modelChanged);
    _modelChanged();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    model.removeListener(_modelChanged);
    generation++;
    reopen?.cancel();
    speech?.stop();
    prompter.dispose();
    camera?.dispose();
    _wake(false);
    super.dispose();
  }

  void _message(String text, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
          SnackBar(content: Text(text), action: action, persist: false));
  }

  void _wake(bool on) {
    // Keeps the screen on while reading; harmless if the platform refuses.
    WakelockPlus.toggle(enable: on).catchError((Object _) {});
  }

  void _modelChanged() {
    if (!mounted) return;
    final problem = model.takeProblem();
    if (problem != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _message(problem));
    }
    if (!recording && remaining == 0) prompter.load(model.current.text);
    prompter.wpm = s.wpm;
    if (s.scrollMode != appliedMode) {
      appliedMode = s.scrollMode;
      if (prompter.running) _stopPrompt();
      prompter.mode = s.scrollMode;
    }
    final setup = opened;
    if (setup != null && setup != wanted) {
      if (setup.quality != s.quality) fallbackQuality = null;
      reopen?.cancel();
      reopen = Timer(const Duration(milliseconds: 500), _applyCamera);
    }
    setState(() {});
  }

  void _applyCamera() {
    if (!mounted || page != 0 || opened == null || opened == wanted) return;
    if (recording || remaining > 0) return;
    if (locked) {
      reopen = Timer(const Duration(milliseconds: 400), _applyCamera);
      return;
    }
    _enable();
  }

  // Prompter

  void _startPrompt() {
    if (prompter.running) return;
    if (prompter.isEmpty) {
      _message('This script is empty. Open Scripts to write or import one.');
      return;
    }
    prompter.wpm = s.wpm;
    prompter.start();
    _wake(true);
    if (prompter.mode == ScrollMode.voice) unawaited(_startVoice());
    if (mounted) setState(() {});
  }

  Future<void> _startVoice() async {
    setState(() => voice = _Voice.starting);
    final engine = speech ??= createSpeechEngine();
    final ok = await engine.prepare();
    bool current() =>
        mounted && prompter.running && prompter.mode == ScrollMode.voice;
    if (!current()) return;
    if (!ok) {
      _voiceLost();
      return;
    }
    await engine.listen(
        localeId: s.voiceLocale, onWords: prompter.hear, onLost: _voiceLost);
    if (!current()) {
      await engine.stop();
    } else if (voice == _Voice.starting) {
      setState(() => voice = _Voice.listening);
    }
  }

  /// Speech recognition is missing or keeps failing: scroll steadily instead.
  void _voiceLost() {
    if (!mounted) return;
    speech?.stop();
    setState(() => voice = _Voice.unavailable);
    prompter.mode = ScrollMode.auto;
    if (voiceWarned) return;
    voiceWarned = true;
    _message(
        'Voice follow is not available right now. The script is scrolling at ${s.wpm.round()} words a minute instead. Check the microphone and speech recognition permissions.');
  }

  void _stopPrompt() {
    prompter.pause();
    speech?.stop();
    voice = _Voice.off;
    prompter.mode = s.scrollMode;
    if (!recording) _wake(false);
    if (mounted) setState(() {});
  }

  void _togglePrompt() => prompter.running ? _stopPrompt() : _startPrompt();

  void _promptFinished() {
    speech?.stop();
    voice = _Voice.off;
    prompter.mode = s.scrollMode;
    if (!mounted) return;
    setState(() {});
    if (rehearse && !recording) {
      _wake(false);
      _rehearsalSummary();
    }
  }

  Future<void> _rehearsalSummary() async {
    final script = model.current;
    final seconds = prompter.active.elapsed.inSeconds;
    final pace = prompter.pace;
    final words = prompter.wordsRead;
    unawaited(model.rehearsed(script.id, seconds, pace));
    final choice = await showModalBottomSheet<String>(
        context: context,
        builder: (context) => SafeArea(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Rehearsal complete',
                          style: TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(script.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: cueDim)),
                      const SizedBox(height: 18),
                      Row(children: [
                        _Stat('Time', cueClock(Duration(seconds: seconds))),
                        _Stat('Words', '$words'),
                        _Stat(
                            'Pace', pace == null ? '–' : '${pace.round()} wpm'),
                      ]),
                      const SizedBox(height: 18),
                      if (pace != null && (pace - s.wpm).abs() >= 5)
                        OutlinedButton.icon(
                            onPressed: () => Navigator.pop(context, 'pace'),
                            icon: const Icon(Icons.speed_rounded),
                            label: Text(
                                'Use ${pace.round()} wpm as my scroll speed')),
                      const SizedBox(height: 6),
                      Row(children: [
                        Expanded(
                            child: OutlinedButton(
                                onPressed: () =>
                                    Navigator.pop(context, 'again'),
                                child: const Text('Rehearse again'))),
                        const SizedBox(width: 10),
                        Expanded(
                            child: FilledButton(
                                onPressed: () =>
                                    Navigator.pop(context, 'record'),
                                child: const Text('Record now'))),
                      ]),
                    ]))));
    if (!mounted) return;
    if (choice == 'pace' && pace != null) {
      model.update(s.copyWith(wpm: pace.clamp(60, 260).roundToDouble()));
      _message('Scroll speed set to ${pace.round()} words a minute');
    } else if (choice == 'again') {
      prompter.restart();
      _startPrompt();
    } else if (choice == 'record') {
      prompter.restart();
      _openStudio(rehearsing: false);
    }
  }

  // Camera

  Future<void> _enable() => _capture(_openCamera);

  Future<void> _openCamera() async {
    if (locked) return;
    final old = camera;
    final firstCamera = cameras.isEmpty;
    setState(() {
      busy = true;
      ready = false;
      camera = null;
      status = 'Opening camera…';
    });
    final token = ++generation;
    final setup = wanted;
    CameraController? next;
    try {
      await old?.dispose();
      cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('No camera found');
      if (firstCamera) {
        final front = cameras
            .indexWhere((c) => c.lensDirection == CameraLensDirection.front);
        cameraIndex = front < 0 ? 0 : front;
      }
      cameraIndex %= cameras.length;
      next = CameraController(cameras[cameraIndex],
          fallbackQuality ?? ResolutionPreset.values.byName(setup.quality),
          enableAudio: setup.mic, fps: setup.fps);
      await next.initialize();
      if (!mounted || token != generation) {
        await next.dispose();
        return;
      }
      camera = next;
      opened = setup;
      setState(() {
        ready = true;
        status = 'Camera ready';
      });
    } catch (e) {
      await next?.dispose();
      if (mounted && token == generation) {
        opened = null;
        setState(() {
          ready = false;
          status = e is CameraException && e.code.contains('ccess')
              ? 'Cueo needs camera access. Allow it in your phone settings, then try again.'
              : 'The camera could not start. Try again or pick a lower quality in Adjust.';
        });
      }
    } finally {
      if (mounted && token == generation) setState(() => busy = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Stop and save before releasing the camera when the app is hidden.
    if (state == AppLifecycleState.paused) {
      restorePreview = page == 0 && (ready || busy);
      unawaited(model.flush());
      unawaited(_background());
    } else if (state == AppLifecycleState.resumed) {
      _restoreCamera();
    }
  }

  void _restoreCamera() {
    if (!mounted ||
        backgrounding ||
        !restorePreview ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    restorePreview = false;
    if (page == 0 && !ready && !locked) unawaited(_enable());
  }

  Future<void> _background() async {
    if (backgrounding || !mounted) return;
    setState(() => backgrounding = true);
    if (remaining > 0 && mounted) setState(() => remaining = 0);
    _stopPrompt();
    try {
      await captureOperation;
      if (!mounted) return;
      if (recording) await _stopRecord();
      generation++;
      final old = camera;
      opened = null;
      setState(() {
        camera = null;
        ready = false;
        status = 'Camera is off';
      });
      await old?.dispose();
    } finally {
      if (mounted) {
        setState(() {
          backgrounding = false;
          busy = false;
        });
        _restoreCamera();
      }
    }
  }

  Future<void> _record() => _capture(_startRecording);

  Future<void> _startRecording() async {
    if (locked || !ready || camera == null) return;
    if (model.root == null) {
      _message('Storage is not available, so a take could not be saved.');
      return;
    }
    final c = camera!;
    _stopPrompt();
    try {
      adjustedQuality = null;
      setState(() {
        busy = true;
        adjusting = false;
        hidden = false;
      });
      prompter.restart();
      for (int i = s.countdown; i > 0; i--) {
        if (!mounted || camera != c) return;
        setState(() => remaining = i);
        unawaited(HapticFeedback.selectionClick());
        await Future<void>.delayed(const Duration(seconds: 1));
        if (!mounted || remaining == 0 || camera != c || backgrounding) return;
      }
      if (!mounted || camera != c || backgrounding) return;
      setState(() {
        remaining = 0;
        busy = true;
      });
      await _startVideoWithFallback(c);
      if (backgrounding && camera?.value.isRecordingVideo != true) return;
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      watch
        ..reset()
        ..start();
      setState(() {
        recording = true;
        paused = false;
      });
      _wake(true);
      // The recording owns the microphone first; voice follow joins after.
      if (s.scrollMode != ScrollMode.manual) _startPrompt();
    } catch (e) {
      if (e is CameraException && _unsupportedVideo(e)) {
        _message(
            'This camera could not record at this size. Switch cameras or pick a lower quality.');
      } else {
        _message('Recording could not start: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          remaining = 0;
          busy = false;
        });
      }
    }
  }

  bool _unsupportedVideo(CameraException error) {
    final reason = (error.description ?? error.code).toLowerCase();
    return reason.contains('supported surface combination') ||
        reason.contains('unsupported size') ||
        reason.contains('unsupported resolution');
  }

  Future<void> _startVideoWithFallback(CameraController current) async {
    final asked = ResolutionPreset.values.byName(s.quality);
    try {
      await current.startVideoRecording();
      return;
    } on CameraException catch (e) {
      if (!_unsupportedVideo(e) || fallbackQuality == ResolutionPreset.medium) {
        rethrow;
      }
    }
    setState(() {
      camera = null;
      ready = false;
      status = 'Adjusting video quality…';
    });
    await current.dispose();
    for (final fallback in [
      if (asked != ResolutionPreset.high) ResolutionPreset.high,
      ResolutionPreset.medium,
    ]) {
      if (!mounted || backgrounding) return;
      final next = CameraController(cameras[cameraIndex], fallback,
          enableAudio: s.mic, fps: 30);
      try {
        await next.initialize();
        if (mounted && !backgrounding) {
          setState(() {
            camera = next;
            ready = true;
          });
          await WidgetsBinding.instance.endOfFrame;
        }
        if (!mounted || backgrounding) {
          camera = null;
          ready = false;
          await next.dispose();
          return;
        }
        await next.startVideoRecording();
      } catch (e) {
        if (mounted) {
          setState(() {
            camera = null;
            ready = false;
          });
        }
        await next.dispose();
        if (e is CameraException &&
            _unsupportedVideo(e) &&
            fallback != ResolutionPreset.medium) {
          continue;
        }
        if (mounted) setState(() => status = 'Camera is off');
        rethrow;
      }
      if (!mounted) {
        await next.dispose();
        return;
      }
      // Remember the size that works so Adjust shows what is really used.
      fallbackQuality = fallback == ResolutionPreset.medium ? fallback : null;
      opened = (quality: 'high', fps: 30, mic: s.mic);
      adjustedQuality = fallback == ResolutionPreset.medium ? '480p' : '720p';
      setState(() {
        camera = next;
        ready = true;
      });
      model.update(s.copyWith(quality: 'high', fps: 30));
      return;
    }
  }

  Future<void> _pauseRecord() => _capture(_toggleRecordingPause);

  Future<void> _toggleRecordingPause() async {
    if (!recording || busy || camera == null) return;
    setState(() => busy = true);
    try {
      if (paused) {
        await camera!.resumeVideoRecording();
        watch.start();
        if (s.scrollMode != ScrollMode.manual && !prompter.finished) {
          _startPrompt();
        }
      } else {
        await camera!.pauseVideoRecording();
        watch.stop();
        _stopPrompt();
      }
      if (mounted) setState(() => paused = !paused);
    } catch (e) {
      _message('This phone could not pause the recording: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _stopRecord() async {
    if (!recording || busy || camera == null) return;
    setState(() => busy = true);
    watch.stop();
    final seconds = watch.elapsed.inSeconds;
    final title = model.current.id.isEmpty ? null : model.current.title;
    try {
      final clip = await camera!.stopVideoRecording();
      final take = TakeStore(model.root!).prepare(File(clip.path));
      model.pending[take.destination.path] = take;
      recording = false;
      _stopPrompt();
      if (mounted) {
        setState(() {
          paused = false;
          savingTake = true;
        });
      }
      await _saveTake(take, script: title, seconds: seconds);
    } catch (e) {
      _message('The camera could not finish the recording: $e');
    } finally {
      if (mounted) {
        setState(() {
          recording = camera?.value.isRecordingVideo == true && !backgrounding;
          paused = recording && camera!.value.isRecordingPaused;
          if (recording && !paused) watch.start();
          savingTake = false;
          busy = false;
        });
        if (!recording) _wake(false);
      }
    }
  }

  Future<void> _saveTake(PendingTake take,
      {String? script, int? seconds}) async {
    try {
      await TakeStore(model.root!).save(take);
    } on EmptyCaptureException {
      model.pending.remove(take.destination.path);
      _message(
          'The camera returned an empty video. Try a lower quality or switch cameras, then record again.');
      return;
    } catch (e) {
      _message('The take is not saved yet. Open Library and tap Retry. $e');
      return;
    }
    model.pending.remove(take.destination.path);
    await model.addTake(take.destination, script: script, seconds: seconds);
    var saved = 'Take saved to Library';
    if (s.saveToGallery) {
      final problem = await copyToGallery(take.destination);
      saved = problem == null
          ? 'Take saved to Library and Photos'
          : 'Take saved to Library. $problem';
    }
    if (adjustedQuality != null) {
      saved = '$saved. Video quality lowered to $adjustedQuality.';
    }
    _message(saved,
        action: SnackBarAction(label: 'View', onPressed: () => _library(2)));
  }

  Future<void> _retryTake(PendingTake take) async {
    if (busy) return;
    setState(() {
      busy = true;
      savingTake = true;
    });
    try {
      await _saveTake(take);
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          savingTake = false;
        });
      }
    }
  }

  // Navigation

  Future<void> _library(int index) async {
    if (locked || page == index) return;
    _stopPrompt();
    reopen?.cancel();
    final old = camera;
    opened = null;
    setState(() {
      page = index;
      camera = null;
      ready = false;
      adjusting = false;
      restorePreview = false;
    });
    if (old != null) {
      await _capture(() async {
        setState(() => busy = true);
        try {
          await old.dispose();
        } finally {
          if (mounted) setState(() => busy = false);
        }
      });
    }
  }

  Future<void> _openStudio(
      {required bool rehearsing, bool adjust = false}) async {
    if (locked) return;
    if (rehearse != rehearsing) _stopPrompt();
    setState(() {
      rehearse = rehearsing;
      adjusting = adjust;
      page = 0;
      if (rehearsing) hidden = false;
    });
    if (!ready) await _enable();
  }

  void _cameraAction() {
    if (locked) return;
    if (page == 0 && !rehearse && ready) {
      _record();
    } else {
      _openStudio(rehearsing: false);
    }
  }

  void _rehearseAction() {
    if (locked) return;
    if (page == 0 && rehearse) {
      _togglePrompt();
    } else {
      _openStudio(rehearsing: true);
    }
  }

  void _adjustAction() {
    if (locked) return;
    if (page == 0) {
      setState(() => adjusting = !adjusting);
    } else {
      _openStudio(rehearsing: rehearse, adjust: true);
    }
  }

  void _useScript(Script script, {required bool rehearsing}) {
    if (locked) return;
    model.select(script.id);
    prompter.restart();
    setState(() => hidden = false);
    _openStudio(rehearsing: rehearsing);
  }

  // Views

  Widget _scriptCard(double w, double full) {
    // The card sits below the top bar, and moves up toward the lens once the
    // bar hides for a take.
    final inset = recording || remaining > 0 ? 6.0 : math.min(54.0, full * .2);
    final h = full - inset;
    final minHeight = math.min(120.0, h);
    final cw = w * (expanded ? .98 : s.cardWidth);
    final ch =
        (h * (expanded ? .9 : s.cardHeight)).clamp(minHeight, h).toDouble();
    final left = (w - cw) * (expanded ? .5 : s.anchorX);
    final top = (h - ch) * (expanded ? .5 : s.anchorY);
    final still = !recording && !prompter.running;
    final modeLabel = switch (prompter.mode) {
      ScrollMode.voice => 'Voice follow',
      ScrollMode.auto => 'Auto · ${s.wpm.round()} wpm',
      ScrollMode.manual => 'Manual scroll',
    };
    return AnimatedPositioned(
        duration: dragging ? Duration.zero : cueSlow,
        curve: cueEase,
        left: left,
        top: inset + top,
        width: cw,
        height: ch,
        child: Container(
            key: const ValueKey('scriptCard'),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: s.opacity),
                border: Border.all(color: Colors.white24),
                borderRadius: BorderRadius.circular(18)),
            child: Stack(children: [
              Column(children: [
                ListenableBuilder(
                    listenable: prompter,
                    builder: (context, _) => LinearProgressIndicator(
                        value: prompter.progress,
                        minHeight: 3,
                        color: cueSky,
                        backgroundColor: Colors.white12)),
                AnimatedSize(
                    duration: cueFast,
                    curve: cueEase,
                    child: still
                        ? GestureDetector(
                            key: const ValueKey('moveScript'),
                            behavior: HitTestBehavior.opaque,
                            onPanStart: (_) => setState(() => dragging = true),
                            onPanEnd: (_) => setState(() => dragging = false),
                            onPanCancel: () => setState(() => dragging = false),
                            onPanUpdate: expanded
                                ? null
                                : (d) => model.update(s.copyWith(
                                    anchorX: (s.anchorX +
                                            d.delta.dx / math.max(1, w - cw))
                                        .clamp(0.0, 1.0)
                                        .toDouble(),
                                    anchorY: (s.anchorY +
                                            d.delta.dy / math.max(1, h - ch))
                                        .clamp(0.0, 1.0)
                                        .toDouble())),
                            child: SizedBox(
                                height: 36,
                                child: Row(children: [
                                  const SizedBox(width: 10),
                                  Icon(
                                      expanded
                                          ? Icons.article_outlined
                                          : Icons.drag_indicator_rounded,
                                      size: 18,
                                      color: Colors.white60),
                                  const SizedBox(width: 6),
                                  Expanded(
                                      child: Text(modeLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.white70,
                                              fontWeight: FontWeight.w600))),
                                  IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'Back to start',
                                      onPressed: prompter.restart,
                                      icon: const Icon(
                                          Icons.restart_alt_rounded,
                                          size: 18)),
                                  IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: expanded
                                          ? 'Smaller script'
                                          : 'Larger script',
                                      onPressed: () =>
                                          setState(() => expanded = !expanded),
                                      icon: Icon(
                                          expanded
                                              ? Icons.close_fullscreen_rounded
                                              : Icons.open_in_full_rounded,
                                          size: 17)),
                                ])))
                        : _voiceStrip()),
                Expanded(
                    child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _togglePrompt,
                        child: PrompterView(
                            controller: prompter,
                            fontSize: s.fontSize,
                            lineHeight: s.lineHeight,
                            mirror: s.mirror))),
              ]),
              if (still && !expanded)
                Positioned(
                    right: 0,
                    bottom: 0,
                    child: Tooltip(
                        message: 'Drag to resize',
                        child: GestureDetector(
                            key: const ValueKey('resizeScript'),
                            behavior: HitTestBehavior.opaque,
                            onPanStart: (_) => setState(() => dragging = true),
                            onPanEnd: (_) => setState(() => dragging = false),
                            onPanCancel: () => setState(() => dragging = false),
                            onPanUpdate: (event) {
                              final width = (cw + event.delta.dx)
                                  .clamp(
                                      w * .4,
                                      math.max(
                                          w * .4, math.min(w * .98, w - left)))
                                  .toDouble();
                              final floor = math.max(minHeight, h * .2);
                              final height = (ch + event.delta.dy)
                                  .clamp(
                                      floor,
                                      math.max(
                                          floor, math.min(h * .8, h - top)))
                                  .toDouble();
                              model.update(s.copyWith(
                                  cardWidth: width / w,
                                  cardHeight:
                                      (height / h).clamp(.2, .8).toDouble(),
                                  anchorX: (left / math.max(1, w - width))
                                      .clamp(0.0, 1.0)
                                      .toDouble(),
                                  anchorY: (top / math.max(1, h - height))
                                      .clamp(0.0, 1.0)
                                      .toDouble()));
                            },
                            child: const SizedBox(
                                width: 44,
                                height: 36,
                                child: Align(
                                    alignment: Alignment(.4, .4),
                                    child: Icon(Icons.south_east_rounded,
                                        size: 16, color: Colors.white70)))))),
            ])));
  }

  /// A slim status line shown instead of the card header while reading.
  Widget _voiceStrip() {
    final (IconData icon, String label, Color color) = switch (voice) {
      _Voice.starting => (Icons.mic_none_rounded, 'Starting voice…', cueDim),
      _Voice.listening => (Icons.mic_rounded, 'Listening', cueSky),
      _Voice.unavailable => (
          Icons.mic_off_rounded,
          'Voice unavailable · auto scroll',
          const Color(0xffffc978)
        ),
      _Voice.off => prompter.mode == ScrollMode.manual
          ? (Icons.swipe_vertical_rounded, 'Drag to scroll', cueDim)
          : prompter.running
              ? (Icons.play_arrow_rounded, 'Scrolling · tap to pause', cueDim)
              : (Icons.pause_rounded, 'Paused · tap to continue', cueDim),
    };
    return SizedBox(
        key: const ValueKey('voiceStrip'),
        height: 24,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          voice == _Voice.listening
              ? _Pulse(child: Icon(icon, size: 13, color: color))
              : Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11,
                      color: color,
                      fontWeight: FontWeight.w600))),
        ]));
  }

  Widget _roundButton(IconData icon, String tooltip, VoidCallback? onPressed) =>
      IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          style: IconButton.styleFrom(
              backgroundColor: Colors.black45, foregroundColor: Colors.white),
          icon: Icon(icon, size: 20));

  Widget _topBar() => Row(children: [
        Flexible(
            child: Material(
                color: Colors.black45,
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: locked ? null : () => _library(1),
                    child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 9, 14, 9),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(
                              rehearse
                                  ? Icons.record_voice_over_rounded
                                  : Icons.description_rounded,
                              size: 16,
                              color: cueSky),
                          const SizedBox(width: 8),
                          Flexible(
                              child: Text(
                                  rehearse
                                      ? 'Rehearsing · ${model.current.title}'
                                      : model.current.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600))),
                        ]))))),
        const SizedBox(width: 8),
        const Spacer(),
        if (ready && cameras.length > 1)
          _roundButton(
              Icons.cameraswitch_rounded,
              'Switch camera',
              locked
                  ? null
                  : () {
                      cameraIndex = (cameraIndex + 1) % cameras.length;
                      _enable();
                    }),
        const SizedBox(width: 4),
        _roundButton(
            hidden ? Icons.visibility_rounded : Icons.visibility_off_rounded,
            hidden ? 'Show script' : 'Hide script', () {
          if (!hidden) _stopPrompt();
          setState(() => hidden = !hidden);
        }),
      ]);

  Widget _recordingPill() => Material(
      key: const ValueKey('recordingControls'),
      color: const Color(0xe6111b29),
      shape: const StadiumBorder(side: BorderSide(color: cueLine)),
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(width: 10),
            _Live(
                builder: (context) => Row(children: [
                      paused
                          ? const Icon(Icons.pause_rounded,
                              size: 14, color: cueDim)
                          : const _Pulse(
                              child:
                                  Icon(Icons.circle, size: 11, color: cueRed)),
                      const SizedBox(width: 8),
                      Text(cueClock(watch.elapsed),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()])),
                    ])),
            const SizedBox(width: 6),
            IconButton(
                tooltip: paused ? 'Resume recording' : 'Pause recording',
                onPressed: busy ? null : _pauseRecord,
                icon: Icon(
                    paused ? Icons.play_arrow_rounded : Icons.pause_rounded)),
            IconButton.filled(
                tooltip: 'Stop and save',
                style: IconButton.styleFrom(
                    backgroundColor: cueRed, foregroundColor: Colors.white),
                onPressed:
                    busy || backgrounding ? null : () => _capture(_stopRecord),
                icon: const Icon(Icons.stop_rounded)),
          ])));

  Widget _rehearseBar() => Material(
      key: const ValueKey('rehearseControls'),
      color: const Color(0xe6111b29),
      shape: const StadiumBorder(side: BorderSide(color: cueLine)),
      child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 6, 4),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _Live(builder: (context) {
              final pace = prompter.pace;
              return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(cueClock(prompter.active.elapsed),
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            fontFeatures: [FontFeature.tabularFigures()])),
                    Text(
                        pace == null
                            ? '${(prompter.progress * 100).round()}% read'
                            : '${pace.round()} wpm · ${(prompter.progress * 100).round()}%',
                        style: const TextStyle(fontSize: 11, color: cueDim)),
                  ]);
            }),
            const SizedBox(width: 10),
            IconButton(
                tooltip: 'Previous paragraph',
                onPressed: () => prompter.skip(-1),
                icon: const Icon(Icons.skip_previous_rounded)),
            IconButton.filled(
                key: const ValueKey('rehearsePlay'),
                tooltip:
                    prompter.running ? 'Pause rehearsal' : 'Start rehearsal',
                iconSize: 28,
                onPressed: _togglePrompt,
                icon: Icon(prompter.running
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded)),
            IconButton(
                tooltip: 'Next paragraph',
                onPressed: () => prompter.skip(1),
                icon: const Icon(Icons.skip_next_rounded)),
          ])));

  Widget _viewfinder() {
    final c = camera;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      return Stack(fit: StackFit.expand, children: [
        const ColoredBox(key: ValueKey('viewfinder'), color: Colors.black),
        if (ready && c != null && c.value.isInitialized)
          Center(child: CameraPreview(c))
        else
          Center(
              child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    busy
                        ? const SizedBox.square(
                            dimension: 26,
                            child: CircularProgressIndicator(strokeWidth: 2.5))
                        : const Icon(Icons.videocam_off_outlined,
                            size: 30, color: Colors.white54),
                    const SizedBox(height: 12),
                    Text(status,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70)),
                    if (!busy && !backgrounding) ...[
                      const SizedBox(height: 12),
                      FilledButton.tonal(
                          onPressed: _enable, child: const Text('Open camera')),
                    ],
                  ]))),
        if (!hidden) _scriptCard(w, h),
        if (!recording && remaining == 0)
          Positioned(top: 8, left: 10, right: 6, child: _topBar()),
        if (remaining > 0)
          Positioned.fill(
              child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => remaining = 0),
                  child: ColoredBox(
                      color: Colors.black38,
                      child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TweenAnimationBuilder<double>(
                                key: ValueKey(remaining),
                                tween: Tween(begin: 1.5, end: 1),
                                duration: const Duration(milliseconds: 420),
                                curve: Curves.easeOutBack,
                                builder: (context, scale, child) =>
                                    Transform.scale(scale: scale, child: child),
                                child: Text('$remaining',
                                    style: const TextStyle(
                                        fontSize: 96,
                                        fontWeight: FontWeight.w800,
                                        shadows: [
                                          Shadow(
                                              color: Colors.black54,
                                              blurRadius: 16)
                                        ]))),
                            const Text('Tap to cancel',
                                style: TextStyle(color: Colors.white70)),
                          ])))),
        Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Center(
                child: AnimatedSwitcher(
                    duration: cueFast,
                    switchInCurve: cueEase,
                    transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                            position: Tween(
                                    begin: const Offset(0, .4),
                                    end: Offset.zero)
                                .animate(animation),
                            child: child)),
                    child: recording
                        ? _recordingPill()
                        : savingTake
                            ? const _Notice('Saving your take…')
                            : rehearse && remaining == 0 && !backgrounding
                                ? _rehearseBar()
                                : const SizedBox.shrink()))),
      ]);
    });
  }

  Widget _studioBody(bool landscape) => PopScope(
      canPop: !adjusting && !recording,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && adjusting) setState(() => adjusting = false);
      },
      child: Flex(
          direction: landscape ? Axis.horizontal : Axis.vertical,
          children: [
            Expanded(child: _viewfinder()),
            AnimatedSize(
                duration: cueSlow,
                curve: cueEase,
                alignment:
                    landscape ? Alignment.centerLeft : Alignment.topCenter,
                child: adjusting && !locked
                    ? LayoutBuilder(
                        builder: (context, box) => Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                            child: SizedBox(
                                width: landscape ? 340 : null,
                                height: landscape
                                    ? null
                                    : math.min(
                                        392,
                                        MediaQuery.sizeOf(context).height *
                                            .46),
                                child: AdjustPanel(
                                    model: model,
                                    cameraLocked: busy,
                                    locales: () => (speech ??=
                                            createSpeechEngine())
                                        .locales(),
                                    onClose: () =>
                                        setState(() => adjusting = false)))))
                    : const SizedBox.shrink()),
          ]));

  @override
  Widget build(BuildContext context) {
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: cueNight),
        child: Scaffold(
          backgroundColor: page == 0 ? Colors.black : cueNight,
          body: SafeArea(
              bottom: locked,
              child: !model.loaded
                  ? const Center(child: CircularProgressIndicator())
                  : AnimatedSwitcher(
                      duration: cueFast,
                      child: switch (page) {
                        0 => KeyedSubtree(
                            key: const ValueKey('studio'),
                            child: _studioBody(landscape)),
                        1 => ScriptsPage(
                            key: const ValueKey('scripts'),
                            model: model,
                            onRecord: (script) =>
                                _useScript(script, rehearsing: false),
                            onRehearse: (script) =>
                                _useScript(script, rehearsing: true)),
                        _ => LibraryPage(
                            key: const ValueKey('library'),
                            model: model,
                            busy: busy,
                            onRetry: _retryTake),
                      })),
          bottomNavigationBar: locked
              ? null
              : StudioDock(
                  page: page,
                  rehearsing: rehearse,
                  adjusting: adjusting,
                  action: page == 0 && !rehearse && ready
                      ? DockAction.record
                      : DockAction.open,
                  onPage: _library,
                  onRehearse: _rehearseAction,
                  onAdjust: _adjustAction,
                  onCamera: _cameraAction),
        ));
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Expanded(
          child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
            color: cueNight, borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          Text(value,
              style:
                  const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          CueLabel(label),
        ]),
      ));
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Material(
      color: const Color(0xe6111b29),
      shape: const StadiumBorder(side: BorderSide(color: cueLine)),
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 12),
            Text(text),
          ])));
}

/// Rebuilds twice a second for clocks.
class _Live extends StatefulWidget {
  const _Live({required this.builder});
  final WidgetBuilder builder;
  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> {
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(
        const Duration(milliseconds: 500), (_) => setState(() {}));
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// A slow breathing fade for live indicators.
class _Pulse extends StatefulWidget {
  const _Pulse({required this.child});
  final Widget child;
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
      opacity: Tween(begin: .35, end: 1.0).animate(controller),
      child: widget.child);
}
