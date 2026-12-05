import 'package:flutter/material.dart';
import 'theme.dart';

/// What the round centre button will do next.
enum DockAction { open, record }

class StudioDock extends StatelessWidget {
  const StudioDock({
    super.key,
    required this.page,
    required this.rehearsing,
    required this.adjusting,
    required this.action,
    required this.onPage,
    required this.onRehearse,
    required this.onAdjust,
    required this.onCamera,
  });

  /// 0 studio, 1 scripts, 2 library.
  final int page;
  final bool rehearsing, adjusting;
  final DockAction action;
  final ValueChanged<int> onPage;
  final VoidCallback onAdjust, onRehearse, onCamera;

  Widget _item(String label, IconData icon, IconData activeIcon, bool active,
      VoidCallback tap) {
    final color = active ? cueSky : const Color(0xffd3deec);
    return Expanded(
        child: Semantics(
            button: true,
            selected: active,
            child: GestureDetector(
                // No ink here: a splash would spread across the whole bar.
                behavior: HitTestBehavior.opaque,
                onTap: tap,
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedScale(
                          scale: active ? 1.12 : 1,
                          duration: cueFast,
                          curve: cueEase,
                          child: Icon(active ? activeIcon : icon,
                              size: 21, color: color)),
                      const SizedBox(height: 2),
                      Flexible(
                          child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(label,
                                  style: TextStyle(
                                      color: color,
                                      fontSize: 11,
                                      fontWeight: active
                                          ? FontWeight.w700
                                          : FontWeight.w500)))),
                      const SizedBox(height: 3),
                      AnimatedContainer(
                          duration: cueFast,
                          curve: cueEase,
                          height: 3,
                          width: active ? 18 : 0,
                          decoration: BoxDecoration(
                              color: cueBlue,
                              borderRadius: BorderRadius.circular(2))),
                    ]))));
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.orientationOf(context) == Orientation.landscape;
    final diameter = compact ? 46.0 : 54.0;
    final record = action == DockAction.record;
    return SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(10, 0, 10, 4),
        child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: SizedBox(
                    height: compact ? 62 : 74,
                    child: Stack(alignment: Alignment.topCenter, children: [
                      Positioned.fill(
                          child: CustomPaint(
                              painter: _DockSurface(diameter),
                              child: Material(
                                  type: MaterialType.transparency,
                                  child: Padding(
                                      padding: const EdgeInsets.only(top: 14),
                                      child: Row(children: [
                                        _item(
                                            'Scripts',
                                            Icons.description_outlined,
                                            Icons.description_rounded,
                                            page == 1,
                                            () => onPage(1)),
                                        _item(
                                            'Rehearse',
                                            Icons.record_voice_over_outlined,
                                            Icons.record_voice_over_rounded,
                                            page == 0 && rehearsing,
                                            onRehearse),
                                        SizedBox(width: diameter + 18),
                                        _item(
                                            'Adjust',
                                            Icons.tune_rounded,
                                            Icons.tune_rounded,
                                            page == 0 && adjusting,
                                            onAdjust),
                                        _item(
                                            'Library',
                                            Icons.video_library_outlined,
                                            Icons.video_library_rounded,
                                            page == 2,
                                            () => onPage(2)),
                                      ]))))),
                      Positioned(
                          top: 0,
                          child: Tooltip(
                              message:
                                  record ? 'Start recording' : 'Open camera',
                              child: Semantics(
                                  button: true,
                                  label: 'Record',
                                  child: GestureDetector(
                                      key: const ValueKey('dockRecord'),
                                      onTap: onCamera,
                                      child: AnimatedContainer(
                                          duration: cueSlow,
                                          curve: cueEase,
                                          width: diameter,
                                          height: diameter,
                                          decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: record
                                                  ? Colors.white
                                                  : cueBlue,
                                              boxShadow: [
                                                BoxShadow(
                                                    color: (record
                                                            ? cueRed
                                                            : cueBlue)
                                                        .withValues(alpha: .45),
                                                    blurRadius: 16,
                                                    offset: const Offset(0, 4))
                                              ]),
                                          child: Center(
                                              child: AnimatedSwitcher(
                                                  duration: cueFast,
                                                  transitionBuilder:
                                                      (child, animation) =>
                                                          ScaleTransition(
                                                              scale: animation,
                                                              child: child),
                                                  child: record
                                                      ? Container(
                                                          key: const ValueKey(
                                                              'dot'),
                                                          width: diameter - 16,
                                                          height: diameter - 16,
                                                          decoration:
                                                              const BoxDecoration(
                                                                  shape: BoxShape
                                                                      .circle,
                                                                  color:
                                                                      cueRed))
                                                      : const Icon(
                                                          Icons
                                                              .videocam_rounded,
                                                          key: ValueKey('cam'),
                                                          size: 25,
                                                          color: Colors
                                                              .white)))))))),
                    ])))));
  }
}

class _DockSurface extends CustomPainter {
  const _DockSurface(this.diameter);
  final double diameter;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Rect.fromLTRB(1, 14, size.width - 1, size.height - 1);
    final base = Path()
      ..addRRect(RRect.fromRectAndRadius(bounds, const Radius.circular(22)));
    final cutout = Path()
      ..addOval(Rect.fromCircle(
          center: Offset(size.width / 2, diameter / 2),
          radius: diameter / 2 + 6));
    final bar = Path.combine(PathOperation.difference, base, cutout);
    canvas.drawPath(bar, Paint()..color = cueSurface);
    canvas.drawPath(
        bar,
        Paint()
          ..color = cueLine
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(_DockSurface old) => diameter != old.diameter;
}
