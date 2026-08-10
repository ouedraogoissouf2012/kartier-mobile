import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('chat_page.dart ne contient plus withOpacity', () {
    final content = File('lib/features/chat/presentation/views/chat_page.dart')
        .readAsStringSync();
    expect(content, isNot(contains('withOpacity')));
  });

  test('message_bubble.dart ne contient plus withOpacity', () {
    final content = File('lib/features/chat/presentation/widgets/message_bubble.dart')
        .readAsStringSync();
    expect(content, isNot(contains('withOpacity')));
  });
}
