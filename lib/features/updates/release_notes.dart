// What a release's notes say, as plain text in the app's language.
//
// Release bodies are Markdown written for the GitHub page. When the body
// marks a section per language (`<!-- ar -->` … `<!-- /ar -->`, and the
// same for `en`), only that section is shown; older releases without
// markers keep the paragraphs written in the app's language. Markdown
// marks (`**`, backticks, headings) and GitHub's generated changelog are
// dropped.

final _arabicLetter = RegExp('[؀-ۿ]');

/// The notes of [body] to show in the app ([arabic]: the app is in Arabic).
String releaseNotesFor(String body, {required bool arabic}) {
  final text = body.replaceAll('\r\n', '\n');
  final lang = arabic ? 'ar' : 'en';
  final marked = RegExp(
    '<!--\\s*$lang\\s*-->(.*?)<!--\\s*/$lang\\s*-->',
    dotAll: true,
  ).firstMatch(text);
  if (marked != null) return _plain(marked[1]!);

  // GitHub's generated "What's Changed" list and changelog link.
  var rest = text;
  final generated = RegExp(
    r"^#+\s*(What's Changed|New Contributors)|^\*\*Full Changelog\*\*",
    multiLine: true,
  ).firstMatch(rest);
  if (generated != null) rest = rest.substring(0, generated.start);
  rest = rest.replaceAll(RegExp('<!--.*?-->', dotAll: true), '');

  final paragraphs = rest
      .split(RegExp(r'\n\s*\n'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  final mine = [
    for (final p in paragraphs)
      if (_arabicLetter.hasMatch(p) == arabic) p,
  ];
  return _plain((mine.isEmpty ? paragraphs : mine).join('\n\n'));
}

String _plain(String markdown) {
  final lines = <String>[];
  for (final raw in markdown.trim().split('\n')) {
    var line = raw.trimRight();
    line = line.replaceFirst(RegExp(r'^\s*#{1,6}\s*'), '');
    line = line.replaceFirstMapped(
      RegExp(r'^(\s*)[-*]\s+'),
      (m) => '${m[1]}• ',
    );
    line = line.replaceAll('**', '').replaceAll('__', '').replaceAll('`', '');
    // [label](url) → label
    line = line.replaceAllMapped(
      RegExp(r'\[([^\]]+)\]\((https?://[^)]+)\)'),
      (m) => m[1]!,
    );
    lines.add(line);
  }
  return lines.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}
