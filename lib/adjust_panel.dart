import 'package:flutter/material.dart';
import 'app_model.dart';
import 'models.dart';
import 'theme.dart';
import 'voice_follow.dart';

enum _Section { scroll, text, camera }

/// Every prompter and camera setting, in three short sections. Changes apply
/// at once to the live preview behind the panel.
class AdjustPanel extends StatefulWidget {
  const AdjustPanel(
      {super.key,
      required this.model,
      required this.onClose,
      required this.locales,
      this.cameraLocked = false});
  final AppModel model;
  final VoidCallback onClose;

  /// Loads the speech recognition languages on this phone.
  final Future<List<SpeechLocale>> Function() locales;

  /// Camera settings cannot change while the camera is busy.
  final bool cameraLocked;

  @override
  State<AdjustPanel> createState() => _AdjustPanelState();
}

class _AdjustPanelState extends State<AdjustPanel> {
  _Section section = _Section.scroll;

  Settings get s => widget.model.settings;
  void set(Settings next) => widget.model.update(next);

  static const _modeHelp = {
    ScrollMode.voice:
        'The script follows your voice and highlights each word as you say it.',
    ScrollMode.auto: 'The script scrolls at a steady speed you choose.',
    ScrollMode.manual: 'The script stays still. Drag it yourself.',
  };

  Widget _slider(String label, String value, double current, double min,
          double max, ValueChanged<double> onChanged,
          {int? divisions}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: CueLabel(label)),
          Text(value,
              style: const TextStyle(
                  color: cueSky, fontWeight: FontWeight.w700, fontSize: 13)),
        ]),
        Slider(
            value: current.clamp(min, max).toDouble(),
            min: min,
            max: max,
            divisions: divisions,
            semanticFormatterCallback: (_) => value,
            onChanged: onChanged),
      ]);

  Widget _toggle(String title, String detail, bool value,
          ValueChanged<bool>? onChanged) =>
      MergeSemantics(
          child: Row(children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(detail, style: const TextStyle(fontSize: 12, color: cueDim)),
        ])),
        Switch(value: value, onChanged: onChanged),
      ]));

  Future<void> _pickLanguage() async {
    final chosen = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        builder: (context) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: .6,
            maxChildSize: .9,
            builder: (context, scroll) => FutureBuilder<List<SpeechLocale>>(
                future: widget.locales(),
                builder: (context, snapshot) {
                  final list = snapshot.data;
                  if (list == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return ListView(controller: scroll, children: [
                    const Padding(
                        padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                        child: Text('Voice language',
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w700))),
                    if (list.isEmpty)
                      const Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                              'Speech recognition is not available on this phone, or permission was not given.',
                              style: TextStyle(color: cueDim))),
                    ListTile(
                        title: const Text('Phone language'),
                        trailing: s.voiceLocale == null
                            ? const Icon(Icons.check_rounded, color: cueSky)
                            : null,
                        onTap: () => Navigator.pop(context, '')),
                    for (final locale in list)
                      ListTile(
                          title: Text(locale.name),
                          trailing: s.voiceLocale == locale.id
                              ? const Icon(Icons.check_rounded, color: cueSky)
                              : null,
                          onTap: () => Navigator.pop(context, locale.id)),
                  ]);
                })));
    if (chosen == null) return;
    set(s.copyWith(voiceLocale: () => chosen.isEmpty ? null : chosen));
  }

  List<Widget> _scroll() => [
        CueChoice<ScrollMode>(
            value: s.scrollMode,
            options: const {
              ScrollMode.voice: 'Voice',
              ScrollMode.auto: 'Auto',
              ScrollMode.manual: 'Manual'
            },
            onChanged: (mode) => set(s.copyWith(scrollMode: mode))),
        Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 14),
            child: Text(_modeHelp[s.scrollMode]!,
                style: const TextStyle(fontSize: 13, color: cueDim))),
        if (s.scrollMode == ScrollMode.voice)
          Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Material(
                  color: cueNight,
                  borderRadius: BorderRadius.circular(14),
                  child: ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      leading:
                          const Icon(Icons.translate_rounded, color: cueSky),
                      title: const Text('Language'),
                      subtitle: Text(s.voiceLocale ?? 'Phone language'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _pickLanguage)))
        else if (s.scrollMode == ScrollMode.auto)
          _slider('Speed', '${s.wpm.round()} words / min', s.wpm, 60, 260,
              (v) => set(s.copyWith(wpm: v.roundToDouble())),
              divisions: 40),
        const CueLabel('Countdown before recording'),
        const SizedBox(height: 8),
        CueChoice<int>(
            value: s.countdown,
            options: const {0: 'Off', 3: '3 s', 5: '5 s', 10: '10 s'},
            onChanged: (v) => set(s.copyWith(countdown: v))),
      ];

  List<Widget> _text() => [
        _slider('Text size', '${s.fontSize.round()}', s.fontSize, 16, 60,
            (v) => set(s.copyWith(fontSize: v.roundToDouble()))),
        _slider(
            'Line spacing',
            '${s.lineHeight.toStringAsFixed(1)}×',
            s.lineHeight,
            1.1,
            2,
            (v) => set(s.copyWith(lineHeight: (v * 10).round() / 10)),
            divisions: 9),
        _slider('Background', '${(s.opacity * 100).round()}%', s.opacity, 0, 1,
            (v) => set(s.copyWith(opacity: v))),
        _toggle('Mirror text', 'For teleprompter glass and mirrors', s.mirror,
            (v) => set(s.copyWith(mirror: v))),
      ];

  List<Widget> _camera() => [
        const CueLabel('Video quality'),
        const SizedBox(height: 8),
        CueChoice<String>(
            value: s.quality,
            enabled: !widget.cameraLocked,
            options: videoQualities,
            onChanged: (v) => set(s.copyWith(quality: v))),
        const SizedBox(height: 14),
        const CueLabel('Frame rate'),
        const SizedBox(height: 8),
        CueChoice<int>(
            value: s.fps,
            enabled: !widget.cameraLocked,
            options: const {24: '24 fps', 30: '30 fps', 60: '60 fps'},
            onChanged: (v) => set(s.copyWith(fps: v))),
        const SizedBox(height: 6),
        const Text(
            'Your phone uses the closest size and frame rate its camera supports.',
            style: TextStyle(fontSize: 12, color: cueDim)),
        const SizedBox(height: 12),
        _toggle('Microphone', 'Record sound with the video', s.mic,
            widget.cameraLocked ? null : (v) => set(s.copyWith(mic: v))),
        const SizedBox(height: 8),
        _toggle('Save to Photos', 'Also copy every take to your gallery',
            s.saveToGallery, (v) => set(s.copyWith(saveToGallery: v))),
      ];

  @override
  Widget build(BuildContext context) => Material(
      color: cueSurface,
      shape: const RoundedRectangleBorder(
          side: BorderSide(color: cueLine),
          borderRadius: BorderRadius.all(Radius.circular(24))),
      clipBehavior: Clip.antiAlias,
      child: ListenableBuilder(
          listenable: widget.model,
          builder: (context, _) => Column(children: [
                Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 6, 0),
                    child: Row(children: [
                      const Expanded(
                          child: Text('Adjust',
                              style: TextStyle(
                                  fontSize: 19, fontWeight: FontWeight.w700))),
                      TextButton(
                          onPressed: () => set(const Settings().copyWith(
                              scriptId: s.scriptId,
                              sortByTitle: s.sortByTitle)),
                          child: const Text('Reset')),
                      IconButton(
                          tooltip: 'Close Adjust',
                          onPressed: widget.onClose,
                          icon: const Icon(Icons.keyboard_arrow_down_rounded)),
                    ])),
                Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                    child: CueChoice<_Section>(
                        value: section,
                        options: const {
                          _Section.scroll: 'Scroll',
                          _Section.text: 'Text',
                          _Section.camera: 'Camera'
                        },
                        onChanged: (v) => setState(() => section = v))),
                Expanded(
                    child: AnimatedSwitcher(
                        duration: cueFast,
                        child: ListView(
                            key: PageStorageKey(section),
                            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                            children: switch (section) {
                              _Section.scroll => _scroll(),
                              _Section.text => _text(),
                              _Section.camera => _camera(),
                            }))),
              ])));
}
