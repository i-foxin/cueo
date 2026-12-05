import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_model.dart';
import 'models.dart';
import 'script_import.dart';
import 'site_help.dart';
import 'take_actions.dart';
import 'theme.dart';

String readingTime(String text, double wpm) {
  final words = wordCount(text);
  if (words == 0) return 'Empty';
  return '${cueDuration(math.max(1, (words * 60 / wpm).round()))} · $words words';
}

class ScriptsPage extends StatefulWidget {
  const ScriptsPage(
      {super.key,
      required this.model,
      required this.onRecord,
      required this.onRehearse});
  final AppModel model;
  final ValueChanged<Script> onRecord, onRehearse;

  @override
  State<ScriptsPage> createState() => _ScriptsPageState();
}

class _ScriptsPageState extends State<ScriptsPage> {
  String query = '';
  AppModel get model => widget.model;

  Future<void> _edit(Script? script) =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ScriptEditor(model: model, script: script)));

  Future<void> _import() async {
    try {
      final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['docx', 'txt', 'md'],
          withData: true);
      if (result == null) return;
      final file = result.files.single;
      final bytes = file.bytes ?? await File(file.path!).readAsBytes();
      final text = extractScript(file.name, bytes);
      if (text.isEmpty) throw const FormatException('No readable text found.');
      final script = await model.addScript(
          file.name.replaceFirst(RegExp(r'\.[^.]+$'), ''), text);
      model.select(script.id);
      if (mounted) showNote(context, 'Imported “${script.title}”');
    } on FormatException catch (e) {
      if (mounted) showNote(context, 'Could not import: ${e.message}');
    } catch (e) {
      if (mounted) showNote(context, 'Could not import: $e');
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      showNote(context, 'There is no text on the clipboard to paste.');
      return;
    }
    final firstLine = text.split('\n').first.trim();
    final script = await model.addScript(
        firstLine.length > 40 ? '${firstLine.substring(0, 40)}…' : firstLine,
        text);
    model.select(script.id);
    if (mounted) await _edit(script);
  }

  Future<void> _more(Script script) async {
    final choice = await showActions(context, title: script.title, actions: [
      const SheetAction(Icons.edit_outlined, 'Edit', 'edit'),
      const SheetAction(
          Icons.record_voice_over_outlined, 'Rehearse', 'rehearse'),
      const SheetAction(Icons.copy_rounded, 'Duplicate', 'copy'),
      SheetAction(
          script.pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
          script.pinned ? 'Unpin' : 'Pin to top',
          'pin'),
      const SheetAction(Icons.ios_share_rounded, 'Share as text', 'share'),
      const SheetAction(Icons.delete_outline_rounded, 'Delete', 'delete',
          danger: true),
    ]);
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'edit':
        await _edit(script);
      case 'rehearse':
        widget.onRehearse(script);
      case 'copy':
        await model.addScript('${script.title} copy', script.text);
      case 'pin':
        await model.saveScript(script.copyWith(pinned: !script.pinned),
            touch: false);
      case 'share':
        await shareText(context, script.title, script.text);
      case 'delete':
        await model.deleteScript(script.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
              persist: false,
              content: Text('Deleted “${script.title}”'),
              action: SnackBarAction(
                  label: 'Undo',
                  onPressed: () => model.saveScript(script, touch: false))));
    }
  }

  Widget _card(Script script, int index) {
    final current = script.id == model.current.id;
    final preview = script.text.trim().split('\n').first;
    return CueEntrance(
        key: ValueKey(script.id),
        index: index,
        child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
                color: cueSurface,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                        color: current ? cueBlue : cueLine,
                        width: current ? 1.4 : 1)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    onTap: () => widget.onRecord(script),
                    onLongPress: () => _more(script),
                    child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                        child: Row(children: [
                          Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                  color: current
                                      ? cueBlue
                                      : const Color(0xff17304f),
                                  borderRadius: BorderRadius.circular(13)),
                              child: Icon(
                                  script.pinned
                                      ? Icons.push_pin_rounded
                                      : Icons.description_rounded,
                                  color: current ? Colors.white : cueSky,
                                  size: 20)),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(script.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700)),
                                if (preview.isNotEmpty)
                                  Text(preview,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 13, color: cueDim)),
                                const SizedBox(height: 3),
                                Text(
                                    [
                                      readingTime(
                                          script.text, model.settings.wpm),
                                      if (script.rehearsals > 0)
                                        'rehearsed ${script.rehearsals}×',
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 12, color: cueSky)),
                              ])),
                          IconButton(
                              tooltip: 'Edit ${script.title}',
                              onPressed: () => _edit(script),
                              icon: const Icon(Icons.edit_outlined, size: 20)),
                          IconButton(
                              tooltip: 'More for ${script.title}',
                              onPressed: () => _more(script),
                              icon: const Icon(Icons.more_vert_rounded,
                                  size: 20)),
                        ]))))));
  }

  Widget _action(IconData icon, String label, VoidCallback onTap,
          {bool primary = false}) =>
      Expanded(
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: primary
                  ? FilledButton.icon(
                      onPressed: onTap,
                      icon: Icon(icon, size: 18),
                      label: Text(label))
                  : OutlinedButton.icon(
                      onPressed: onTap,
                      icon: Icon(icon, size: 18),
                      label: Text(label))));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final needle = query.trim().toLowerCase();
        final all = model.scripts;
        final list = needle.isEmpty
            ? all
            : all
                .where((s) =>
                    s.title.toLowerCase().contains(needle) ||
                    s.text.toLowerCase().contains(needle))
                .toList();
        return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              Row(children: [
                const Expanded(
                    child: Text('Scripts',
                        style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.6))),
                IconButton(
                    tooltip: model.settings.sortByTitle
                        ? 'Sorted A to Z. Show newest first'
                        : 'Newest first. Sort A to Z',
                    onPressed: () => model.update(model.settings
                        .copyWith(sortByTitle: !model.settings.sortByTitle)),
                    icon: Icon(model.settings.sortByTitle
                        ? Icons.sort_by_alpha_rounded
                        : Icons.schedule_rounded)),
                IconButton(
                    tooltip: 'Help and privacy',
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const SiteHelp())),
                    icon: const Icon(Icons.help_outline_rounded)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _action(Icons.add_rounded, 'New', () => _edit(null),
                    primary: true),
                _action(Icons.file_upload_outlined, 'Import', _import),
                _action(Icons.content_paste_rounded, 'Paste', _paste),
              ]),
              const SizedBox(height: 12),
              if (all.length > 3 || needle.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                        onChanged: (value) => setState(() => query = value),
                        textInputAction: TextInputAction.search,
                        decoration: const InputDecoration(
                            hintText: 'Search titles and text',
                            prefixIcon: Icon(Icons.search_rounded)))),
              if (all.isEmpty)
                const _Empty(Icons.description_outlined, 'No scripts yet',
                    'Tap New to write one, or import a Word or text file.')
              else if (list.isEmpty)
                const _Empty(Icons.search_off_rounded, 'No matching scripts',
                    'Try a different word.')
              else ...[
                const Padding(
                    padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Text('Tap a script to open it in the camera.',
                        style: TextStyle(fontSize: 12, color: cueDim))),
                for (final (index, script) in list.indexed)
                  _card(script, index),
              ],
            ]);
      });
}

class _Empty extends StatelessWidget {
  const _Empty(this.icon, this.title, this.detail);
  final IconData icon;
  final String title, detail;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(children: [
        Icon(icon, size: 40, color: cueLine),
        const SizedBox(height: 12),
        Text(title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(detail,
            textAlign: TextAlign.center, style: const TextStyle(color: cueDim)),
      ]));
}

/// Full-screen writing view. Changes are saved as you type and on leaving.
class ScriptEditor extends StatefulWidget {
  const ScriptEditor({super.key, required this.model, this.script});
  final AppModel model;

  /// Null to write a new script.
  final Script? script;
  @override
  State<ScriptEditor> createState() => _ScriptEditorState();
}

class _ScriptEditorState extends State<ScriptEditor> {
  late Script script = widget.script ?? Script.create('', '');
  late final title = TextEditingController(text: script.title);
  late final body = TextEditingController(text: script.text);
  final undo = UndoHistoryController();
  final bodyFocus = FocusNode();
  Timer? timer;
  bool dirty = false;

  @override
  void initState() {
    super.initState();
    title.addListener(_changed);
    body.addListener(_changed);
  }

  void _changed() {
    if (title.text == script.title && body.text == script.text) return;
    dirty = true;
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 900), _save);
    setState(() {});
  }

  void _save() {
    timer?.cancel();
    if (!dirty) return;
    // A new script with nothing in it is not worth keeping.
    final isNew = widget.model.script(script.id) == null;
    if (isNew && title.text.trim().isEmpty && body.text.trim().isEmpty) return;
    dirty = false;
    final name = title.text.trim();
    script = script.copyWith(
        title: name.isEmpty
            ? (isNew ? widget.model.freeTitle('Untitled') : 'Untitled')
            : name,
        text: body.text);
    widget.model.saveScript(script);
    if (isNew) widget.model.select(script.id);
  }

  void _insertCue() {
    const cue = '[pause] ';
    final selection = body.selection;
    final at = selection.isValid ? selection.start : body.text.length;
    final end = selection.isValid ? selection.end : body.text.length;
    body.value = TextEditingValue(
        text: body.text.replaceRange(at, end, cue),
        selection: TextSelection.collapsed(offset: at + cue.length));
    bodyFocus.requestFocus();
  }

  @override
  void dispose() {
    timer?.cancel();
    title.dispose();
    body.dispose();
    undo.dispose();
    bodyFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
      // Save before the page closes, however it is closed.
      onPopInvokedWithResult: (_, __) => _save(),
      child: _page(context));

  Widget _page(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text(widget.script == null ? 'New script' : 'Edit script'),
          actions: [
            ValueListenableBuilder<UndoHistoryValue>(
                valueListenable: undo,
                builder: (context, value, _) => Row(children: [
                      IconButton(
                          tooltip: 'Undo',
                          onPressed: value.canUndo ? undo.undo : null,
                          icon: const Icon(Icons.undo_rounded)),
                      IconButton(
                          tooltip: 'Redo',
                          onPressed: value.canRedo ? undo.redo : null,
                          icon: const Icon(Icons.redo_rounded)),
                    ])),
            TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Done')),
            const SizedBox(width: 4),
          ]),
      body: SafeArea(
          child: Column(children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
            child: TextField(
                controller: title,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                decoration: const InputDecoration(
                    hintText: 'Title',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none))),
        const Divider(height: 1, color: cueLine),
        Expanded(
            child: TextField(
                controller: body,
                focusNode: bodyFocus,
                undoController: undo,
                autofocus: widget.script == null,
                expands: true,
                maxLines: null,
                textAlignVertical: TextAlignVertical.top,
                textCapitalization: TextCapitalization.sentences,
                keyboardType: TextInputType.multiline,
                style: const TextStyle(fontSize: 17, height: 1.5),
                decoration: const InputDecoration(
                    hintText:
                        'Write or paste your script here.\n\nPut notes to yourself in [square brackets]. Cueo shows them but does not wait for you to say them.',
                    hintMaxLines: 6,
                    filled: false,
                    contentPadding: EdgeInsets.fromLTRB(18, 14, 18, 14),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none))),
        Container(
            decoration: const BoxDecoration(
                color: cueSurface,
                border: Border(top: BorderSide(color: cueLine))),
            padding: const EdgeInsets.fromLTRB(18, 4, 8, 4),
            child: Row(children: [
              Expanded(
                  child: Text(readingTime(body.text, widget.model.settings.wpm),
                      style: const TextStyle(fontSize: 13, color: cueDim))),
              TextButton.icon(
                  onPressed: _insertCue,
                  icon: const Icon(Icons.add_comment_outlined, size: 18),
                  label: const Text('Add note')),
            ])),
      ])));
}
