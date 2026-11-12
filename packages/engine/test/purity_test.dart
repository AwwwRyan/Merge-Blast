import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('engine sources never import Flutter or dart:ui', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      if (src.contains('package:flutter') || src.contains("'dart:ui'")) offenders.add(f.path);
    }
    expect(offenders, isEmpty);
  });
}
