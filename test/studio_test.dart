import 'dart:io';
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:cueo/app_model.dart';
import 'package:cueo/main.dart';
import 'package:cueo/studio_dock.dart';
import 'package:cueo/voice_follow.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _PreviewCamera extends CameraPlatform {
  int opens = 0;
  int closes = 0;
  @override
  Future<List<CameraDescription>> availableCameras() async => const [
        CameraDescription(
            name: 'front',
            lensDirection: CameraLensDirection.front,
            sensorOrientation: 90)
      ];
  @override
  Future<int> createCameraWithSettings(CameraDescription cameraDescription,
          MediaSettings? mediaSettings) async =>
      ++opens;
  @override
  Future<void> initializeCamera(int cameraId,
      {ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown}) async {}
  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) =>
      Stream.value(CameraInitializedEvent(
          cameraId, 1280, 720, ExposureMode.auto, true, FocusMode.auto, true));
  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) => Stream.multi((_) {});
  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      const Stream.empty();
  @override
  Widget buildPreview(int cameraId) =>
      const SizedBox.expand(key: ValueKey('test-camera-feed'));
  @override
  Future<void> dispose(int cameraId) async {
    closes++;
  }
}

class _Speech implements SpeechEngine {
  ValueChanged<String>? say;
  bool listening = false;
  @override
  Future<bool> prepare() async => true;
  @override
  Future<void> listen(
      {String? localeId,
      required ValueChanged<String> onWords,
      required VoidCallback onLost}) async {
    say = onWords;
    listening = true;
  }

  @override
  Future<void> stop() async => listening = false;
  @override
  Future<List<SpeechLocale>> locales() async =>
      const [(id: 'en_IN', name: 'English (India)')];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory storage;
  late _PreviewCamera camera;
  late _Speech speech;
  late CameraPlatform previous;
  const channel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() async {
    previous = CameraPlatform.instance;
    camera = _PreviewCamera();
    CameraPlatform.instance = camera;
    speech = _Speech();
    createSpeechEngine = () => speech;
    storage = await Directory.systemTemp.createTemp('cueo_studio_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => storage.path);
  });

  tearDown(() async {
    CameraPlatform.instance = previous;
    createSpeechEngine = DeviceSpeechEngine.new;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    try {
      await storage.delete(recursive: true);
    } on FileSystemException {
      // A settings write started by the test may still hold a file open.
    }
  });

  Future<void> launch(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final model = AppModel();
    await tester.runAsync(model.load);
    await tester.pumpWidget(CueoApp(model: model));
    await tester.pumpAndSettle();
  }

  Finder dock(String label) =>
      find.descendant(of: find.byType(StudioDock), matching: find.text(label));
  final card = find.byKey(const ValueKey('scriptCard'));
  final feed = find.byKey(const ValueKey('test-camera-feed'));
  double progress(WidgetTester tester) => tester
      .widget<LinearProgressIndicator>(find.descendant(
          of: card, matching: find.byType(LinearProgressIndicator)))
      .value!;

  testWidgets('scripts, adjust, voice rehearsal and library on a phone',
      (tester) async {
    await launch(tester, const Size(390, 844));
    expect(find.text('Welcome to Cueo'), findsOneWidget);
    final centers = ['Scripts', 'Rehearse', 'Adjust', 'Library']
        .map((label) => tester.getCenter(dock(label)).dx)
        .toList();
    expect(centers, orderedEquals([...centers]..sort()));
    expect(tester.getCenter(find.byKey(const ValueKey('dockRecord'))).dx,
        closeTo(195, 1));

    // Choosing a script opens it over the camera.
    await tester.tap(find.text('Welcome to Cueo'));
    await tester.pumpAndSettle();
    expect(feed, findsOneWidget);
    expect(find.byTooltip('Start recording'), findsOneWidget);
    final preview = find.byKey(const ValueKey('viewfinder'));
    expect(tester.getRect(preview).contains(tester.getCenter(card)), isTrue);
    expect(tester.getSize(preview).height, greaterThan(844 * .7));

    // The card can be resized by its corner and keeps its place.
    final original = tester.getRect(card);
    await tester.drag(
        find.byKey(const ValueKey('resizeScript')), const Offset(-60, 70));
    await tester.pumpAndSettle();
    final resized = tester.getRect(card);
    expect(resized.width, lessThan(original.width));
    expect(resized.height, greaterThan(original.height));
    expect(resized.topLeft.dx, closeTo(original.left, 1));
    expect(resized.topLeft.dy, closeTo(original.top, 1));

    // Adjust opens under the live camera and applies changes at once.
    await tester.tap(dock('Adjust'));
    await tester.pumpAndSettle();
    expect(feed, findsOneWidget);
    expect(tester.getRect(feed).bottom,
        lessThanOrEqualTo(tester.getRect(find.text('Reset')).top));
    expect(find.text('Language'), findsOneWidget);
    await tester.tap(find.text('Auto'));
    await tester.pumpAndSettle();
    expect(find.text('Speed'.toUpperCase()), findsOneWidget);
    expect(find.textContaining('Auto · 130 wpm'), findsOneWidget);
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    expect(find.text('MIRROR TEXT'), findsNothing);
    expect(find.text('Mirror text'), findsOneWidget);
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();
    final opens = camera.opens;
    await tester.tap(find.text('720p'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(camera.opens, opens + 1, reason: 'camera reopens at the new size');
    await tester.tap(find.text('Scroll'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voice'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Reset'), findsNothing);

    // Rehearsal follows the voice and lights up progress.
    await tester.tap(dock('Rehearse'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rehearseControls')), findsOneWidget);
    expect(progress(tester), 0);
    await tester.tap(find.byKey(const ValueKey('rehearsePlay')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(speech.listening, isTrue);
    expect(find.text('Listening'), findsOneWidget);
    speech.say!('welcome to cueo start reading this out loud');
    await tester.pump(const Duration(milliseconds: 150));
    final early = progress(tester);
    expect(early, greaterThan(0));
    // The highlight walks word by word to the last word heard, then stops
    // at the end of the phrase.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final spoken = progress(tester);
    expect(spoken, greaterThan(early));
    expect(spoken, closeTo(8 / 83, .001));
    speech.say!('something else entirely');
    await tester.pump(const Duration(milliseconds: 300));
    expect(progress(tester), spoken);
    await tester.tap(find.byKey(const ValueKey('rehearsePlay')));
    await tester.pumpAndSettle();
    expect(speech.listening, isFalse);

    // Leaving the studio releases the camera.
    final closes = camera.closes;
    await tester.tap(dock('Library'));
    await tester.pumpAndSettle();
    expect(find.text('No takes yet'), findsOneWidget);
    expect(feed, findsNothing);
    expect(camera.closes, closes + 1);
    await tester.tap(dock('Scripts'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Cueo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('studio fits a landscape phone and a small phone',
      (tester) async {
    await launch(tester, const Size(844, 390));
    await tester.tap(find.byKey(const ValueKey('dockRecord')));
    await tester.pumpAndSettle();
    final preview = find.byKey(const ValueKey('viewfinder'));
    expect(feed, findsOneWidget);
    expect(camera.opens, 1);
    expect(tester.getSize(preview).width, greaterThan(844 * .9));
    await tester.tap(dock('Adjust'));
    await tester.pumpAndSettle();
    expect(tester.getRect(feed).right,
        lessThanOrEqualTo(tester.getRect(find.text('Reset')).left));
    await tester.tap(find.byTooltip('Close Adjust'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();
    expect(tester.getRect(preview).contains(tester.getRect(card).bottomRight),
        isTrue);
    await tester.tap(dock('Rehearse'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rehearseControls')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
