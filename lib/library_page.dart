import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'app_model.dart';
import 'models.dart';
import 'site_help.dart';
import 'take_actions.dart';
import 'take_store.dart';
import 'theme.dart';

String _takeLine(Take take) => [
      cueDate(take.created),
      if (take.seconds != null) cueClock(Duration(seconds: take.seconds!)),
      cueSize(take.bytes),
    ].join(' · ');

/// Renames, copies, shares or deletes a take. Returns true if it was deleted.
Future<bool> runTakeAction(
    BuildContext context, AppModel model, Take take, String action) async {
  switch (action) {
    case 'rename':
      final name = await askText(context,
          title: 'Rename take', initial: take.title, hint: 'Take name');
      if (name != null) await model.renameTake(take, name);
    case 'favorite':
      await model.favoriteTake(take, !take.favorite);
    case 'photos':
      final problem = await copyToGallery(take.file);
      if (context.mounted) {
        showNote(context, problem ?? 'Copied to Photos, in the Cueo album');
      }
    case 'share':
      await shareFile(context, take.file);
    case 'delete':
      if (!await confirmDelete(context,
          title: 'Delete this take?',
          detail:
              '“${take.title}” will be removed from Cueo. Copies you saved to Photos or shared stay where they are.')) {
        return false;
      }
      final deleted = await model.deleteTake(take);
      if (deleted && context.mounted) showNote(context, 'Take deleted');
      return deleted;
  }
  return false;
}

class LibraryPage extends StatefulWidget {
  const LibraryPage(
      {super.key,
      required this.model,
      required this.onRetry,
      required this.busy});
  final AppModel model;
  final ValueChanged<PendingTake> onRetry;
  final bool busy;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  bool favorites = false;
  AppModel get model => widget.model;

  @override
  void initState() {
    super.initState();
    model.refreshTakes();
  }

  Future<void> _more(Take take) async {
    final choice = await showActions(context, title: take.title, actions: [
      const SheetAction(Icons.play_arrow_rounded, 'Play', 'play'),
      const SheetAction(Icons.edit_outlined, 'Rename', 'rename'),
      SheetAction(
          take.favorite ? Icons.star_rounded : Icons.star_outline_rounded,
          take.favorite ? 'Remove from favourites' : 'Add to favourites',
          'favorite'),
      const SheetAction(
          Icons.add_photo_alternate_outlined, 'Save to Photos', 'photos'),
      const SheetAction(Icons.ios_share_rounded, 'Share', 'share'),
      const SheetAction(Icons.delete_outline_rounded, 'Delete', 'delete',
          danger: true),
    ]);
    if (!mounted || choice == null) return;
    if (choice == 'play') {
      _play(take);
    } else {
      await runTakeAction(context, model, take, choice);
    }
  }

  void _play(Take take) => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TakePlayer(model: model, fileName: take.fileName)));

  Widget _card(Take take, int index) => CueEntrance(
      key: ValueKey(take.fileName),
      index: index,
      child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
              color: cueSurface,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: cueLine)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                  onTap: () => _play(take),
                  onLongPress: () => _more(take),
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 2, 10),
                      child: Row(children: [
                        Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xff1d4f86),
                                      Color(0xff12243b)
                                    ]),
                                borderRadius: BorderRadius.circular(14)),
                            child: const Icon(Icons.play_arrow_rounded,
                                color: Colors.white, size: 28)),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(take.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 3),
                              Text(_takeLine(take),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12, color: cueDim)),
                            ])),
                        IconButton(
                            tooltip: take.favorite
                                ? 'Remove from favourites'
                                : 'Add to favourites',
                            onPressed: () =>
                                model.favoriteTake(take, !take.favorite),
                            icon: AnimatedSwitcher(
                                duration: cueFast,
                                transitionBuilder: (child, animation) =>
                                    ScaleTransition(
                                        scale: animation, child: child),
                                child: Icon(
                                    take.favorite
                                        ? Icons.star_rounded
                                        : Icons.star_outline_rounded,
                                    key: ValueKey(take.favorite),
                                    color: take.favorite
                                        ? const Color(0xffffc978)
                                        : cueDim,
                                    size: 22))),
                        IconButton(
                            tooltip: 'More for ${take.title}',
                            onPressed: () => _more(take),
                            icon:
                                const Icon(Icons.more_vert_rounded, size: 20)),
                      ]))))));

  Widget _pendingCard(PendingTake take) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
          color: const Color(0xff2a2113),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: Color(0xff6b5320))),
          child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(children: [
                      Icon(Icons.error_outline_rounded,
                          color: Color(0xffffc978), size: 20),
                      SizedBox(width: 8),
                      Text('This take is not saved yet',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                    const Padding(
                        padding: EdgeInsets.only(top: 4, right: 8),
                        child: Text(
                            'Free up some space on your phone, then try again.',
                            style: TextStyle(fontSize: 13, color: cueDim))),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      TextButton(
                          onPressed: widget.busy
                              ? null
                              : () async {
                                  if (await confirmDelete(context,
                                      title: 'Discard this take?',
                                      detail:
                                          'The unsaved recording will be removed for good.')) {
                                    await model.discardPending(take);
                                  }
                                },
                          child: const Text('Discard')),
                      FilledButton.tonal(
                          onPressed:
                              widget.busy ? null : () => widget.onRetry(take),
                          child: const Text('Retry')),
                    ]),
                  ]))));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final all = model.takes;
        final list = favorites ? all.where((t) => t.favorite).toList() : all;
        return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              Row(children: [
                const Expanded(
                    child: Text('Library',
                        style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.6))),
                IconButton(
                    tooltip: 'Help and privacy',
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const SiteHelp())),
                    icon: const Icon(Icons.help_outline_rounded)),
              ]),
              Text(
                  all.isEmpty
                      ? 'Takes stay on this phone until you share them.'
                      : '${all.length} ${all.length == 1 ? 'take' : 'takes'} · ${cueSize(model.takesBytes)} on this phone',
                  style: const TextStyle(color: cueDim)),
              const SizedBox(height: 14),
              for (final take in model.pending.values) _pendingCard(take),
              if (all.any((t) => t.favorite) || favorites)
                Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: CueChoice<bool>(
                        value: favorites,
                        options: const {false: 'All takes', true: 'Favourites'},
                        onChanged: (v) => setState(() => favorites = v))),
              if (list.isEmpty && model.pending.isEmpty)
                Padding(
                    padding: const EdgeInsets.symmetric(
                        vertical: 48, horizontal: 24),
                    child: Column(children: [
                      const Icon(Icons.video_library_outlined,
                          size: 40, color: cueLine),
                      const SizedBox(height: 12),
                      Text(favorites ? 'No favourites yet' : 'No takes yet',
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                          favorites
                              ? 'Tap the star on a take to keep it here.'
                              : 'Tap the round button below to open the camera and record your first take.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: cueDim)),
                    ])),
              for (final (index, take) in list.indexed) _card(take, index),
            ]);
      });
}

/// Plays one take with scrubbing, skip and speed controls.
class TakePlayer extends StatefulWidget {
  const TakePlayer({super.key, required this.model, required this.fileName});
  final AppModel model;
  final String fileName;
  @override
  State<TakePlayer> createState() => _TakePlayerState();
}

class _TakePlayerState extends State<TakePlayer> {
  VideoPlayerController? player;
  String? error;
  double speed = 1;

  Take? get take {
    for (final take in widget.model.takes) {
      if (take.fileName == widget.fileName) return take;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final file = take?.file;
    if (file == null) {
      error = 'This take is no longer on the phone.';
      return;
    }
    final controller = player = VideoPlayerController.file(file);
    controller.addListener(_changed);
    controller.initialize().then((_) {
      if (mounted) controller.play();
    }).catchError((Object e) {
      if (mounted) setState(() => error = 'This video could not be played.');
    });
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    player?.removeListener(_changed);
    player?.dispose();
    super.dispose();
  }

  void _seek(int seconds) {
    final value = player!.value;
    final target = value.position + Duration(seconds: seconds);
    player!.seekTo(target < Duration.zero
        ? Duration.zero
        : target > value.duration
            ? value.duration
            : target);
  }

  Future<void> _act(String action) async {
    final current = take;
    if (current == null) return;
    if (action == 'delete') await player?.pause();
    if (!mounted) return;
    final deleted = await runTakeAction(context, widget.model, current, action);
    if (deleted && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) {
        final current = take;
        final value = player?.value;
        final started = value != null && value.isInitialized;
        final length = started ? value.duration.inMilliseconds : 0;
        return Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
                backgroundColor: Colors.black,
                title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(current?.title ?? 'Take',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700)),
                      if (current != null)
                        Text(
                            [
                              cueDate(current.created),
                              if (started)
                                '${value.size.width.round()} × ${value.size.height.round()}',
                            ].join(' · '),
                            style:
                                const TextStyle(fontSize: 12, color: cueDim)),
                    ]),
                actions: [
                  if (current != null) ...[
                    IconButton(
                        tooltip: current.favorite
                            ? 'Remove from favourites'
                            : 'Add to favourites',
                        onPressed: () => _act('favorite'),
                        icon: Icon(
                            current.favorite
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: current.favorite
                                ? const Color(0xffffc978)
                                : null)),
                    IconButton(
                        tooltip: 'Rename',
                        onPressed: () => _act('rename'),
                        icon: const Icon(Icons.edit_outlined)),
                  ],
                ]),
            body: SafeArea(
                child: Column(children: [
              Expanded(
                  child: Center(
                      child: error != null
                          ? Padding(
                              padding: const EdgeInsets.all(32),
                              child: Text(error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: cueDim)))
                          : !started
                              ? const CircularProgressIndicator()
                              : GestureDetector(
                                  onTap: () => value.isPlaying
                                      ? player!.pause()
                                      : player!.play(),
                                  child: AspectRatio(
                                      aspectRatio: value.aspectRatio,
                                      child: VideoPlayer(player!))))),
              if (started) ...[
                Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                    child: Row(children: [
                      const SizedBox(width: 8),
                      Text(cueClock(value.position),
                          style: const TextStyle(
                              fontSize: 12,
                              fontFeatures: [FontFeature.tabularFigures()])),
                      Expanded(
                          child: Slider(
                              value: value.position.inMilliseconds
                                  .clamp(0, length)
                                  .toDouble(),
                              max: length <= 0 ? 1 : length.toDouble(),
                              semanticFormatterCallback: (v) =>
                                  cueClock(Duration(milliseconds: v.round())),
                              onChanged: (v) => player!
                                  .seekTo(Duration(milliseconds: v.round())))),
                      Text(cueClock(value.duration),
                          style: const TextStyle(
                              fontSize: 12,
                              fontFeatures: [FontFeature.tabularFigures()])),
                      const SizedBox(width: 8),
                    ])),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  TextButton(
                      onPressed: () {
                        setState(() => speed = speed == 1
                            ? 1.5
                            : speed == 1.5
                                ? 2
                                : 1);
                        player!.setPlaybackSpeed(speed);
                      },
                      child: Text(
                          '${speed == speed.roundToDouble() ? speed.round() : speed}×',
                          semanticsLabel: 'Playback speed $speed')),
                  IconButton(
                      tooltip: 'Back 10 seconds',
                      onPressed: () => _seek(-10),
                      icon: const Icon(Icons.replay_10_rounded)),
                  const SizedBox(width: 8),
                  IconButton.filled(
                      tooltip: value.isPlaying ? 'Pause' : 'Play',
                      iconSize: 34,
                      onPressed: () =>
                          value.isPlaying ? player!.pause() : player!.play(),
                      icon: Icon(value.isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded)),
                  const SizedBox(width: 8),
                  IconButton(
                      tooltip: 'Forward 10 seconds',
                      onPressed: () => _seek(10),
                      icon: const Icon(Icons.forward_10_rounded)),
                  const SizedBox(width: 48),
                ]),
              ],
              if (current != null)
                Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: Row(children: [
                      Expanded(
                          child: OutlinedButton.icon(
                              onPressed: () => _act('photos'),
                              icon: const Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 18),
                              label: const Text('Photos'))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: FilledButton.icon(
                              onPressed: () => _act('share'),
                              icon:
                                  const Icon(Icons.ios_share_rounded, size: 18),
                              label: const Text('Share'))),
                      const SizedBox(width: 4),
                      IconButton(
                          tooltip: 'Delete take',
                          onPressed: () => _act('delete'),
                          icon: Icon(Icons.delete_outline_rounded,
                              color: Theme.of(context).colorScheme.error)),
                    ])),
            ])));
      });
}
