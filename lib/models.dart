import 'dart:io';

enum ScrollMode { voice, auto, manual }

int _ids = 0;
String newId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${(_ids++).toRadixString(36)}';

DateTime _date(Object? value, DateTime fallback) =>
    value is int ? DateTime.fromMillisecondsSinceEpoch(value) : fallback;

class Script {
  const Script(
      {required this.id,
      required this.title,
      required this.text,
      required this.created,
      required this.updated,
      this.pinned = false,
      this.rehearsals = 0,
      this.paceWpm,
      this.lastRunSeconds});

  factory Script.create(String title, String text) {
    final now = DateTime.now();
    return Script(
        id: newId(), title: title, text: text, created: now, updated: now);
  }

  /// Reads current entries and the first release's {title, text} entries.
  factory Script.fromJson(Map<dynamic, dynamic> json) {
    final now = DateTime.now();
    return Script(
        id: json['id'] is String ? json['id'] as String : newId(),
        title: '${json['title'] ?? 'Untitled'}',
        text: '${json['text'] ?? ''}',
        created: _date(json['created'], now),
        updated: _date(json['updated'], now),
        pinned: json['pinned'] == true,
        rehearsals: json['rehearsals'] is int ? json['rehearsals'] as int : 0,
        paceWpm: (json['paceWpm'] as num?)?.toDouble(),
        lastRunSeconds: json['lastRunSeconds'] as int?);
  }

  final String id, title, text;
  final DateTime created, updated;
  final bool pinned;

  /// Completed rehearsals, with the pace and length of the latest one.
  final int rehearsals;
  final double? paceWpm;
  final int? lastRunSeconds;

  Script copyWith(
          {String? title,
          String? text,
          DateTime? updated,
          bool? pinned,
          int? rehearsals,
          double? paceWpm,
          int? lastRunSeconds}) =>
      Script(
          id: id,
          title: title ?? this.title,
          text: text ?? this.text,
          created: created,
          updated: updated ?? this.updated,
          pinned: pinned ?? this.pinned,
          rehearsals: rehearsals ?? this.rehearsals,
          paceWpm: paceWpm ?? this.paceWpm,
          lastRunSeconds: lastRunSeconds ?? this.lastRunSeconds);

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'text': text,
        'created': created.millisecondsSinceEpoch,
        'updated': updated.millisecondsSinceEpoch,
        if (pinned) 'pinned': true,
        if (rehearsals > 0) 'rehearsals': rehearsals,
        if (paceWpm != null) 'paceWpm': paceWpm,
        if (lastRunSeconds != null) 'lastRunSeconds': lastRunSeconds,
      };
}

/// Video sizes offered in Adjust, keyed by the camera preset name.
const videoQualities = {'high': '720p', 'veryHigh': '1080p', 'ultraHigh': '4K'};

class Settings {
  const Settings(
      {this.scrollMode = ScrollMode.voice,
      this.wpm = 130,
      this.fontSize = 24,
      this.lineHeight = 1.35,
      this.opacity = .5,
      this.mirror = false,
      this.countdown = 3,
      this.quality = 'veryHigh',
      this.fps = 30,
      this.mic = true,
      this.saveToGallery = false,
      this.cardWidth = .92,
      this.cardHeight = .32,
      this.anchorX = .5,
      this.anchorY = .02,
      this.voiceLocale,
      this.scriptId,
      this.sortByTitle = false});

  factory Settings.fromJson(Map<dynamic, dynamic> json) {
    const d = Settings();
    double number(String key, double fallback, double min, double max) {
      final value = json[key];
      return value is num
          ? value.toDouble().clamp(min, max).toDouble()
          : fallback;
    }

    final mode = json['scrollMode'];
    final fps = json['fps'];
    final countdown = json['countdown'];
    return Settings(
        scrollMode: ScrollMode.values
            .firstWhere((m) => m.name == mode, orElse: () => d.scrollMode),
        wpm: number('wpm', d.wpm, 60, 260),
        fontSize: number('fontSize', d.fontSize, 14, 64),
        lineHeight: number('lineHeight', d.lineHeight, 1.1, 2),
        opacity: number('opacity', d.opacity, 0, 1),
        mirror: json['mirror'] == true,
        countdown:
            const [0, 3, 5, 10].contains(countdown) ? countdown as int : 3,
        quality: videoQualities.containsKey(json['quality'])
            ? json['quality'] as String
            : d.quality,
        fps: const [24, 30, 60].contains(fps) ? fps as int : 30,
        mic: json['mic'] != false,
        saveToGallery: json['saveToGallery'] == true,
        cardWidth: number('cardWidth', d.cardWidth, .4, .98),
        cardHeight: number('cardHeight', d.cardHeight, .2, .8),
        anchorX: number('anchorX', d.anchorX, 0, 1),
        anchorY: number('anchorY', d.anchorY, 0, 1),
        voiceLocale: json['voiceLocale'] as String?,
        scriptId: json['scriptId'] as String?,
        sortByTitle: json['sortByTitle'] == true);
  }

  final ScrollMode scrollMode;
  final double wpm, fontSize, lineHeight, opacity;
  final bool mirror, mic, saveToGallery, sortByTitle;
  final int countdown, fps;
  final String quality;

  /// Script card size and position as fractions of the viewfinder.
  final double cardWidth, cardHeight, anchorX, anchorY;

  /// Speech recognition language, or null for the phone's language.
  final String? voiceLocale;

  /// The script loaded in the prompter.
  final String? scriptId;

  Settings copyWith(
          {ScrollMode? scrollMode,
          double? wpm,
          double? fontSize,
          double? lineHeight,
          double? opacity,
          bool? mirror,
          int? countdown,
          String? quality,
          int? fps,
          bool? mic,
          bool? saveToGallery,
          double? cardWidth,
          double? cardHeight,
          double? anchorX,
          double? anchorY,
          String? Function()? voiceLocale,
          String? scriptId,
          bool? sortByTitle}) =>
      Settings(
          scrollMode: scrollMode ?? this.scrollMode,
          wpm: wpm ?? this.wpm,
          fontSize: fontSize ?? this.fontSize,
          lineHeight: lineHeight ?? this.lineHeight,
          opacity: opacity ?? this.opacity,
          mirror: mirror ?? this.mirror,
          countdown: countdown ?? this.countdown,
          quality: quality ?? this.quality,
          fps: fps ?? this.fps,
          mic: mic ?? this.mic,
          saveToGallery: saveToGallery ?? this.saveToGallery,
          cardWidth: cardWidth ?? this.cardWidth,
          cardHeight: cardHeight ?? this.cardHeight,
          anchorX: anchorX ?? this.anchorX,
          anchorY: anchorY ?? this.anchorY,
          voiceLocale: voiceLocale == null ? this.voiceLocale : voiceLocale(),
          scriptId: scriptId ?? this.scriptId,
          sortByTitle: sortByTitle ?? this.sortByTitle);

  Map<String, Object?> toJson() => {
        'scrollMode': scrollMode.name,
        'wpm': wpm,
        'fontSize': fontSize,
        'lineHeight': lineHeight,
        'opacity': opacity,
        'mirror': mirror,
        'countdown': countdown,
        'quality': quality,
        'fps': fps,
        'mic': mic,
        'saveToGallery': saveToGallery,
        'cardWidth': cardWidth,
        'cardHeight': cardHeight,
        'anchorX': anchorX,
        'anchorY': anchorY,
        'voiceLocale': voiceLocale,
        'scriptId': scriptId,
        'sortByTitle': sortByTitle,
      };
}

/// A saved recording with the details kept beside it.
class Take {
  const Take(
      {required this.file,
      required this.bytes,
      required this.created,
      this.name,
      this.script,
      this.seconds,
      this.favorite = false});
  final File file;
  final int bytes;
  final DateTime created;

  /// A name the user gave the take.
  final String? name;

  /// Title of the script that was on screen.
  final String? script;
  final int? seconds;
  final bool favorite;

  String get fileName => file.uri.pathSegments.last;
  String get title => name ?? script ?? 'Take';
}
