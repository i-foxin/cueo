import 'package:flutter/material.dart';

const cueBlue = Color(0xff2f8cff);
const cueSky = Color(0xff8cc4ff);
const cueNight = Color(0xff070d16);
const cueSurface = Color(0xff111b29);
const cueRaised = Color(0xff1a2738);
const cueLine = Color(0xff27374c);
const cueRed = Color(0xffff5a6a);
const cueDim = Color(0xff9fb0c6);

const cueEase = Curves.easeOutCubic;
const cueFast = Duration(milliseconds: 180);
const cueSlow = Duration(milliseconds: 320);

ThemeData cueTheme() {
  final scheme =
      ColorScheme.fromSeed(seedColor: cueBlue, brightness: Brightness.dark)
          .copyWith(
              primary: cueBlue,
              onPrimary: Colors.white,
              secondary: cueSky,
              surface: cueNight,
              surfaceContainer: cueSurface,
              surfaceContainerHigh: cueRaised,
              surfaceContainerHighest: cueRaised,
              outlineVariant: cueLine,
              error: cueRed);
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: cueNight,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
        backgroundColor: cueNight,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0),
    sliderTheme: const SliderThemeData(
        trackHeight: 4,
        activeTrackColor: cueBlue,
        inactiveTrackColor: cueLine,
        thumbColor: Colors.white,
        overlayShape: RoundSliderOverlayShape(overlayRadius: 18)),
    switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? cueBlue : cueLine),
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent)),
    snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: cueRaised,
        contentTextStyle: const TextStyle(color: Colors.white),
        actionTextColor: cueSky,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: cueSurface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)))),
    dialogTheme: DialogThemeData(
        backgroundColor: cueSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
    inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cueSurface,
        isDense: true,
        hintStyle: const TextStyle(color: cueDim),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: cueLine)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: cueLine)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: cueBlue, width: 1.4))),
  );
}

/// "1 min 20 s" style duration for lists.
String cueDuration(int seconds) {
  if (seconds < 60) return '$seconds sec';
  final rest = seconds % 60;
  return rest == 0 ? '${seconds ~/ 60} min' : '${seconds ~/ 60} min $rest sec';
}

/// "02:07" style clock.
String cueClock(Duration d) {
  final s = d.inSeconds;
  final mm = (s ~/ 60).toString().padLeft(2, '0');
  final ss = (s % 60).toString().padLeft(2, '0');
  return '$mm:$ss';
}

String cueSize(int bytes) => bytes >= 1073741824
    ? '${(bytes / 1073741824).toStringAsFixed(2)} GB'
    : '${(bytes / 1048576).toStringAsFixed(1)} MB';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec'
];

String cueDate(DateTime d) {
  final now = DateTime.now();
  final hm =
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  if (d.year == now.year && d.month == now.month && d.day == now.day) {
    return 'Today $hm';
  }
  final year = d.year == now.year ? '' : ' ${d.year}';
  return '${d.day} ${_months[d.month - 1]}$year, $hm';
}

/// Small uppercase section label used across pages and panels.
class CueLabel extends StatelessWidget {
  const CueLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
      style: const TextStyle(
          fontSize: 11,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w700,
          color: cueDim));
}

/// A row of mutually exclusive pills.
class CueChoice<T> extends StatelessWidget {
  const CueChoice(
      {super.key,
      required this.value,
      required this.options,
      required this.onChanged,
      this.enabled = true});
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
          color: cueNight, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        for (final option in options.entries)
          Expanded(
              child: Semantics(
                  button: true,
                  selected: option.key == value,
                  child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: enabled && option.key != value
                          ? () => onChanged(option.key)
                          : null,
                      child: AnimatedContainer(
                          duration: cueFast,
                          curve: cueEase,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: option.key == value
                                  ? cueBlue
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(11)),
                          child: Text(option.value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: option.key == value
                                      ? Colors.white
                                      : enabled
                                          ? cueDim
                                          : cueLine))))))
      ]));
}

/// Fades and lifts its child in once, for list entrances.
class CueEntrance extends StatelessWidget {
  const CueEntrance({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + 40 * index.clamp(0, 8)),
      curve: cueEase,
      builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
              offset: Offset(0, 12 * (1 - t)), child: child)),
      child: child);
}
