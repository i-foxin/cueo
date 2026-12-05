import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cueo/script_import.dart';

void main() {
  test('UTF8 text with BOM and word count', () {
    final value = extractScript('hello.txt',
        Uint8List.fromList(utf8.encode('\uFEFFHello world\nagain')));
    expect(value, 'Hello world\nagain');
    expect(wordCount(value), 3);
  });
  test('DOCX paragraphs and inline runs', () {
    final xml = utf8.encode(
        '<w:document xmlns:w="urn:test"><w:body><w:p><w:r><w:t>Hello </w:t></w:r><w:r><w:t>world</w:t></w:r></w:p><w:p><w:r><w:t>Next</w:t><w:br/><w:t>line</w:t></w:r></w:p></w:body></w:document>');
    final a = Archive()
      ..addFile(ArchiveFile('word/document.xml', xml.length, xml));
    final bytes = Uint8List.fromList(ZipEncoder().encode(a)!);
    expect(extractScript('sample.docx', bytes), 'Hello world\n\nNext\nline');
  });
  test('Reject unsupported formats', () {
    expect(() => extractScript('old.doc', Uint8List(0)), throwsFormatException);
  });
}
