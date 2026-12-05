import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Reads the text of a Word .docx or a plain text file.
String extractScript(String name, Uint8List bytes) {
  if (bytes.length > 20 * 1024 * 1024) {
    throw const FormatException('The file is larger than 20 MB.');
  }
  final ext = name.split('.').last.toLowerCase();
  if (ext == 'txt' || ext == 'md') {
    try {
      return utf8.decode(bytes).replaceFirst('﻿', '').trim();
    } on FormatException {
      // Older editors save plain text in a single-byte encoding.
      return latin1.decode(bytes).trim();
    }
  }
  if (ext != 'docx') {
    throw const FormatException('Choose a Word .docx or a plain text file.');
  }
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes, verify: true);
  } catch (_) {
    throw const FormatException('This Word file could not be opened.');
  }
  final doc = zip.findFile('word/document.xml');
  if (doc == null || doc.size > 10 * 1024 * 1024) {
    throw const FormatException('This Word file could not be opened.');
  }
  final xml = XmlDocument.parse(utf8.decode(doc.content as List<int>));
  return xml.descendants
      .whereType<XmlElement>()
      .where((e) => e.name.local == 'p')
      .map((p) => p.descendants.whereType<XmlElement>().map((e) {
            switch (e.name.local) {
              case 't':
                return e.innerText;
              case 'tab':
                return '\t';
              case 'br':
                return '\n';
              default:
                return '';
            }
          }).join())
      .join('\n\n')
      .trim();
}

int wordCount(String s) =>
    s.trim().isEmpty ? 0 : s.trim().split(RegExp(r'\s+')).length;
