/// Automatic moderation of what a student is about to post.
///
/// Three verdicts:
/// * [ChatVerdict.clean] — send it as it is.
/// * [ChatVerdict.masked] — hide the offending word, post the message. A
///   student who wrote "cheating" in a sentence should not lose the post.
/// * [ChatVerdict.blocked] — do not post at all. Explicit abuse never reaches
///   the chat; the student gets a clear reason and can rephrase.
///
/// The engine works on the raw text, so it catches the usual disguises:
/// `F*ck`, `f.u.c.k`, `FUC K`, `fuuuck`. It knows English, Hindi and
/// Gujarati, both in the Latin script and in Devanagari/Gujarati script.
///
/// The same words are enforced again on the server (`isCleanText` in
/// `firestore.rules`) — this list is the friendly half, the rules are the
/// authority. `test/chat_moderation_test.dart` fails when the two drift apart.
library;

import 'package:flutter/foundation.dart';

/// What should happen to a message.
enum ChatVerdict {
  /// Nothing wrong.
  clean,

  /// The word is hidden, the message is still posted.
  masked,

  /// The message must not be posted.
  blocked,
}

/// The outcome of screening one message.
class ChatModerationResult {
  final ChatVerdict verdict;

  /// The text to post — the masked version when [verdict] is
  /// [ChatVerdict.masked], the original otherwise.
  final String text;

  /// The words that triggered the verdict.
  final List<String> words;

  const ChatModerationResult({
    required this.verdict,
    required this.text,
    this.words = const <String>[],
  });

  bool get isBlocked => verdict == ChatVerdict.blocked;
  bool get isMasked => verdict == ChatVerdict.masked;
}

/// Thrown when a message is refused before it is sent.
class ChatBlockedException implements Exception {
  /// The words that got the message refused.
  final List<String> words;

  const ChatBlockedException(this.words);

  /// A message the student can act on.
  String get message =>
      'This message was blocked because it contains abusive language. '
      'Please rephrase it.';

  @override
  String toString() => 'ChatBlockedException(${words.join(', ')})';
}

/// Screens messages before they are posted.
class ChatModeration {
  const ChatModeration._();

  /// Words that are hidden but still allowed. Insults and spam.
  static const List<String> maskedWords = <String>[
    // English
    'idiot', 'stupid', 'fool', 'dumb', 'moron', 'loser', 'jerk', 'trash',
    'garbage', 'rubbish', 'nonsense', 'pathetic', 'shut up', 'hate you',
    'scam', 'spam', 'hack', 'cheat', 'whatsapp', 'telegram', 'free money',
    'click here', 'buy followers',
    // Hindi, Latin script
    'bakwas', 'bekaar', 'pagal', 'budha', 'chhotu', 'ganda', 'dimagi',
    'jalebi', 'kamiya',
    // Hindi, Devanagari
    'बकवास', 'बेकार', 'पागल', 'मूर्ख', 'छोटू', 'गंदा', 'बेवकूफ', 'कमीना',
    // Gujarati, Latin script
    'bakwas', 'bekaar', 'pagal', 'hudku', 'bakay', 'chokdi', 'chhotu',
    'ganda', 'mutu',
    // Gujarati, script
    'બકવાસ', 'બેકાર', 'પાગલ', 'છોટું', 'ગંદુ', 'મૂર્ખ', 'બેકાર',
  ];

  /// Words that must not reach the chat. Explicit abuse, slurs and threats.
  static const List<String> blockedWords = <String>[
    // English
    'fuck', 'motherfucker', 'bullshit', 'bitch', 'cunt', 'slut', 'whore',
    'bastard', 'dickhead', 'asshole', 'douchebag', 'retarded', 'rape',
    'kill yourself', 'kill you', 'die already', 'porn', 'nude',
    // Hindi, Latin script
    'madarchod', 'behenchod', 'bhosdi', 'bsdk', 'chutiya', 'randi',
    'harami', 'kutiya', 'lauda', 'saala', 'kamina', 'chod',
    // Hindi, Devanagari
    'माँदरचोद', 'बहनचोद', 'भोसड़ी', 'चूतिया', 'रांडी', 'हरामी', 'कुतिया',
    'लौड़ा', 'साला', 'सालो', 'सेक्स', 'पोर्न',
    // Gujarati, Latin script
    'bhosdi', 'bhosdi che', 'chod', 'chutiya', 'gandu', 'randi', 'harami',
    'kutiya', 'lodu', 'laudo', 'gandu',
    // Gujarati, script
    'ભોસડી', 'ભોસડી છે', 'ચૂતિયા', 'ગંદુ', 'રાંડી', 'હરામી', 'કુતિયા',
    'લૌડુ', 'સાળો', 'સેક્સ', 'પોર્ન',
  ];

  /// Words of two or more that are looked for as a phrase.
  static const List<String> blockedPhrases = <String>[
    'kill yourself', 'kill you', 'bhosdi che', 'bhosdi che',
  ];

  /// Letters people swap for others to slip a word past a filter.
  static const Map<String, String> _lookalikes = <String, String>{
    '0': 'o',
    '1': 'i',
    '3': 'e',
    '4': 'a',
    '5': 's',
    '7': 't',
    '@': 'a',
    '\$': 's',
    '|': 'i',
  };

  /// Everything that is not a letter, a digit or a space.
  static final RegExp _punctuation =
      RegExp(r"[^a-z0-9ऀ-ॿ઀-૿\s]");

  /// Three or more of the same letter in a row.
  static final RegExp _repeats = RegExp(r"(.)\1+");

  /// A word, a number or a piece of non-Latin script.
  static final RegExp _token = RegExp(r"[^\s]+");

  /// The severe words written with letters or spaces in between, like
  /// `f.u.c.k` or `FUC K`. The same patterns are in `firestore.rules`.
  static const List<String> obfuscatedPatterns = <String>[
    r'f[\W_]*u?[\W_]*c[\W_]*k',
    r'b[\W_]*i?[\W_]*t[\W_]*c[\W_]*h',
    r'c[\W_]*u?[\W_]*n[\W_]*t',
    r'b[\W_]*o?[\W_]*s[\W_]*d[\W_]*i',
    r'm[\W_]*a?[\W_]*d[\W_]*a?[\W_]*r[\W_]*c[\W_]*h[\W_]*o?[\W_]*d',
  ];

  /// Lowercases, folds lookalike letters and drops punctuation, so that
  /// `F*ck`, `f.u.c.k` and `FUC K` all end up as `fuck`.
  static String normalize(String text) {
    final StringBuffer buffer = StringBuffer();
    for (final int rune in text.toLowerCase().runes) {
      final String character = String.fromCharCode(rune);
      buffer.write(_lookalikes[character] ?? character);
    }
    return buffer.toString().replaceAll(_punctuation, '').trim();
  }

  /// `shit` and `shittttt` are the same word.
  static String _squeeze(String word) =>
      word.replaceAll(_repeats, r'$1');

  /// `fuck` and `fck` are the same word.
  static String _withoutVowels(String word) =>
      word.replaceAll(RegExp('[aeiou]'), '');

  /// Whether two words are the same word, however it was spelled.
  static bool _sameWord(String left, String right) {
    if (left == right) return true;
    if (_squeeze(left) == _squeeze(right)) return true;
    // Only for Latin words of a decent length, so that stripping the vowels
    // cannot turn two innocent words into one.
    if (left.length >= 4 && right.length >= 4 && _isLatin(left)) {
      return _withoutVowels(left) == _withoutVowels(right);
    }
    return false;
  }

  static bool _isLatin(String word) =>
      RegExp(r'^[a-z0-9]+$').hasMatch(word);

  /// Screens [raw] and says what should happen to it.
  static ChatModerationResult screen(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return const ChatModerationResult(verdict: ChatVerdict.clean, text: '');
    }

    // A word split by dots or spaces is still that word.
    final String lowered = trimmed.toLowerCase();
    for (final String pattern in obfuscatedPatterns) {
      if (RegExp(pattern, caseSensitive: false).hasMatch(lowered)) {
        return ChatModerationResult(
          verdict: ChatVerdict.blocked,
          text: trimmed,
          words: const <String>['blocked word'],
        );
      }
    }

    final List<String> blocked = <String>[];
    final List<String> masked = <String>[];
    final StringBuffer out = StringBuffer();
    int cursor = 0;

    for (final Match match in _token.allMatches(trimmed)) {
      final String token = match.group(0)!;
      final String normalized = normalize(token);

      // The original text is kept as it is — only the masked words change.
      out.write(trimmed.substring(cursor, match.start));
      if (_hits(token, normalized, blockedWords)) {
        blocked.add(token);
      } else if (_hits(token, normalized, maskedWords)) {
        masked.add(token);
        out.write('*' * token.length);
      } else {
        out.write(token);
      }
      cursor = match.end;
    }
    out.write(trimmed.substring(cursor));

    final String text = out.toString();

    // Phrases are looked for in the whole message.
    final String whole = normalize(trimmed);
    for (final String phrase in blockedPhrases) {
      final String needle = normalize(phrase);
      if (needle.isNotEmpty && whole.contains(needle)) {
        blocked.add(phrase);
      }
    }

    if (blocked.isNotEmpty) {
      return ChatModerationResult(
        verdict: ChatVerdict.blocked,
        text: trimmed,
        words: blocked,
      );
    }
    if (masked.isNotEmpty) {
      return ChatModerationResult(
        verdict: ChatVerdict.masked,
        text: text,
        words: masked,
      );
    }
    return ChatModerationResult(verdict: ChatVerdict.clean, text: trimmed);
  }

  /// Whether [token] is one of [words], however it was spelled.
  static bool _hits(
    String token,
    String normalized,
    List<String> words,
  ) {
    for (final String word in words) {
      final String needle = normalize(word);
      if (needle.isEmpty) continue;
      if (_sameWord(normalized, needle)) return true;
    }
    return false;
  }

  /// The words of [text] that would get it refused.
  static List<String> blockedWordsIn(String text) =>
      screen(text).words;

  /// Every word that is on a list, for the drift test against the rules.
  @visibleForTesting
  static List<String> get allWords => <String>[
    ...maskedWords,
    ...blockedWords,
    ...blockedPhrases,
  ];
}
