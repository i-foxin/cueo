import 'dart:io';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

void showNote(BuildContext context, String text) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Rect? _origin(BuildContext context) {
  final box = context.findRenderObject();
  return box is RenderBox && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
}

/// Opens the phone's share sheet for a recording.
Future<void> shareFile(BuildContext context, File file) async {
  try {
    await Share.shareXFiles([XFile(file.path)],
        sharePositionOrigin: _origin(context));
  } catch (e) {
    if (context.mounted) showNote(context, 'Sharing did not work: $e');
  }
}

/// Opens the share sheet for a script as plain text.
Future<void> shareText(BuildContext context, String title, String text) async {
  try {
    await Share.share(text,
        subject: title, sharePositionOrigin: _origin(context));
  } catch (e) {
    if (context.mounted) showNote(context, 'Sharing did not work: $e');
  }
}

/// Copies a recording to the phone's gallery, in a Cueo album.
/// Returns null on success, or a sentence explaining what went wrong.
Future<String?> copyToGallery(File file) async {
  try {
    if (!await Gal.hasPermission(toAlbum: true) &&
        !await Gal.requestPermission(toAlbum: true)) {
      return 'Allow Cueo to add to Photos in your phone settings to copy takes there.';
    }
    await Gal.putVideo(file.path, album: 'Cueo');
    return null;
  } on GalException catch (e) {
    return switch (e.type) {
      GalExceptionType.permissionDenied =>
        'Allow Cueo to add to Photos in your phone settings to copy takes there.',
      GalExceptionType.notEnoughSpace =>
        'There is not enough free space to copy it to Photos.',
      GalExceptionType.notSupportedFormat =>
        'Photos does not accept this video format.',
      _ => 'It could not be copied to Photos.',
    };
  } catch (_) {
    return 'It could not be copied to Photos.';
  }
}

/// A confirm dialog for actions that cannot be undone.
Future<bool> confirmDelete(BuildContext context,
    {required String title, required String detail}) async {
  final ok = await showDialog<bool>(
      context: context,
      builder: (context) =>
          AlertDialog(title: Text(title), content: Text(detail), actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep')),
            FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete')),
          ]));
  return ok == true;
}

/// Asks for a short piece of text, such as a new name.
Future<String?> askText(BuildContext context,
    {required String title, required String initial, String? hint}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
              title: Text(title),
              content: TextField(
                  controller: controller,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(hintText: hint),
                  onSubmitted: (value) => Navigator.pop(context, value)),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, controller.text),
                    child: const Text('Save')),
              ]));
  controller.dispose();
  return result;
}

/// One row in an action sheet.
class SheetAction extends StatelessWidget {
  const SheetAction(this.icon, this.label, this.value,
      {super.key, this.danger = false});
  final IconData icon;
  final String label, value;
  final bool danger;
  @override
  Widget build(BuildContext context) {
    final color = danger ? Theme.of(context).colorScheme.error : null;
    return ListTile(
        leading: Icon(icon, color: color),
        title: Text(label, style: TextStyle(color: color)),
        onTap: () => Navigator.pop(context, value));
  }
}

Future<String?> showActions(BuildContext context,
        {required String title, required List<SheetAction> actions}) =>
    showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
                child: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
                  child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)))),
              ...actions,
              const SizedBox(height: 8),
            ]))));
