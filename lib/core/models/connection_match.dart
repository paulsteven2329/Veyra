/// Derived only from visible profiles. No chat content or stored similarity scores.
class ConnectionMatch {
  const ConnectionMatch({this.accepted, this.topic, this.score = 0});
  final DateTime? accepted;
  final String? topic;
  final double score;

  static final _words = RegExp(
    r'[\p{L}][\p{L}\p{M}\p{N}]*[+#]*',
    unicode: true,
  );
  static const _skip = {
    'and',
    'with',
    'the',
    'for',
    'from',
    'you',
    'your',
    'our',
    'are',
    'about',
    'who',
    'this',
    'that',
    'into',
    'work',
    'working',
    'interested',
    'love',
    'like',
    'passionate',
    'based',
    'building',
    'learning',
    'using',
    'have',
    'new',
    'hello',
    'here',
    'always',
    'looking',
    'just',
    'more',
    'all',
    'things',
    'experience',
    'years',
    'enjoy',
    'currently',
  };
  static Set<String> keywords(String bio) => {
    for (final m in _words.allMatches(bio.toLowerCase()))
      if ((m[0]!.length >= 3 ||
              const {
                'ai',
                'ml',
                'ux',
                'ui',
                'go',
                'vr',
                'ar',
                'pm',
                'js',
                'c#',
              }.contains(m[0])) &&
          !_skip.contains(m[0]))
        m[0]!,
  };

  factory ConnectionMatch.compare(
    Set<String> mine,
    String bio,
    String? acceptedAt,
  ) {
    final other = keywords(bio);
    final shared = mine.intersection(other);
    // Jaccard similarity normalizes for long bios and repeated keywords.
    return ConnectionMatch(
      accepted: DateTime.tryParse(acceptedAt ?? '')?.toLocal(),
      topic: shared.firstOrNull,
      score: shared.isEmpty
          ? 0
          : shared.length / (mine.length + other.length - shared.length),
    );
  }
}
