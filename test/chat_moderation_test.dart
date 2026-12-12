import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:khudkibook/services/chat_moderation.dart';
import 'package:khudkibook/services/chat_service.dart';

void main() {
  group('ChatModeration', () {
    test('an ordinary message is left alone', () {
      final ChatModerationResult result = ChatModeration.screen(
        'Does anybody have the Unit 2 notes?',
      );

      expect(result.verdict, ChatVerdict.clean);
      expect(result.text, 'Does anybody have the Unit 2 notes?');
    });

    test('an insult is hidden but the message is still posted', () {
      final ChatModerationResult result =
          ChatModeration.screen('you are an idiot');

      expect(result.verdict, ChatVerdict.masked);
      expect(result.text, 'you are an *****');
      expect(result.text.contains('idiot'), isFalse);
    });

    test('a masked message keeps its line breaks', () {
      final ChatModerationResult result = ChatModeration.screen(
        'first line\nsecond idiot line',
      );

      expect(result.text, 'first line\nsecond ***** line');
    });

    test('explicit abuse is refused', () {
      expect(
        ChatModeration.screen('you fuck').verdict,
        ChatVerdict.blocked,
      );
    });

    test('a disguised slur is refused too', () {
      for (final String text in <String>[
        'F*ck you',
        'f.u.c.k you',
        'FUC K you',
        'fuuuck you',
      ]) {
        expect(
          ChatModeration.screen(text).verdict,
          ChatVerdict.blocked,
          reason: text,
        );
      }
    });

    test('regional abuse is refused in every script', () {
      for (final String text in <String>[
        'bhosdi che',
        'भोसड़ी',
        'ભોસડી છે',
        'माँदरचोद',
        'माँदरचोद',
      ]) {
        expect(
          ChatModeration.screen(text).verdict,
          ChatVerdict.blocked,
          reason: text,
        );
      }
    });

    test('a word that merely contains a listed one is left alone', () {
      expect(
        ChatModeration.screen('I attended a hackathon').verdict,
        ChatVerdict.clean,
      );
      expect(
        ChatModeration.screen('the classification of the assignment').verdict,
        ChatVerdict.clean,
      );
      expect(
        ChatModeration.screen('scandal in the college').verdict,
        ChatVerdict.clean,
      );
    });

    test('the clean-up function knows every word of the list', () {
      final Map<String, dynamic> wordlist = jsonDecode(
        File('functions/wordlist.json').readAsStringSync(),
      ) as Map<String, dynamic>;

      expect(
        (wordlist['blocked'] as List<dynamic>).cast<String>().toSet(),
        unorderedEquals(ChatModeration.blockedWords.toSet()),
      );
      expect(
        (wordlist['phrases'] as List<dynamic>).cast<String>().toSet(),
        unorderedEquals(ChatModeration.blockedPhrases.toSet()),
      );
      expect(
        (wordlist['obfuscated'] as List<dynamic>).cast<String>(),
        ChatModeration.obfuscatedPatterns,
      );
    });

    test('the server rules know every word of the list', () {
      final String rules = File('firestore.rules').readAsStringSync();
      final RegExpMatch? match =
          RegExp(r"return !value\.matches\('(.*)'\);").firstMatch(rules);
      expect(match, isNotNull, reason: 'isCleanText is missing from the rules');

      final String regex = match!.group(1)!;
      for (final String word in ChatModeration.allWords) {
        expect(
          regex.contains(word),
          isTrue,
          reason: '"$word" is not enforced by firestore.rules',
        );
      }
    });
  });

  group('ChatService moderation wiring', () {
    test('screened posts the masked text instead of the raw insult', () {
      expect(
        ChatService.screened('you are an idiot'),
        'you are an *****',
      );
    });

    test('screened refuses explicit abuse before it reaches Firestore', () {
      expect(
        () => ChatService.screened('you fuck'),
        throwsA(isA<ChatBlockedException>()),
      );
    });
  });
}
