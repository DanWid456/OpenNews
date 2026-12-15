import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html;

import '../app_state.dart';
import '../l10n.dart';
import '../models.dart';
import '../widgets/tiles.dart';

/// Ablenkungsfreie Leseansicht für Artikel, deren Feed den Volltext liefert.
class ReaderScreen extends StatelessWidget {
  final Article article;
  const ReaderScreen({super.key, required this.article});

  List<String> _paragraphs() {
    final fragment = html.parseFragment(article.content ?? '');
    final out = <String>[];
    for (final e
        in fragment.querySelectorAll('p, h2, h3, h4, li, blockquote')) {
      final t = e.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (t.isNotEmpty) out.add(t);
    }
    if (out.isEmpty) {
      for (final line in (fragment.text ?? '').split('\n')) {
        final t = line.trim();
        if (t.isNotEmpty) out.add(t);
      }
    }
    return out;
  }

  Future<void> _showTypographySheet(BuildContext context) async {
    final app = AppState.instance;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListenableBuilder(
          listenable: app,
          builder: (_, __) {
            final theme = Theme.of(sheet);
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr('text_size'),
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<double>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                          value: 0.9,
                          label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(tr('size_small')))),
                      ButtonSegment(
                          value: 1.0,
                          label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(tr('size_normal')))),
                      ButtonSegment(
                          value: 1.15,
                          label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(tr('size_large')))),
                      ButtonSegment(
                          value: 1.3,
                          label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(tr('size_xlarge')))),
                    ],
                    selected: {_closest(app.textScale, const [0.9, 1.0, 1.15, 1.3])},
                    onSelectionChanged: (s) => app.setTextScale(s.first),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    tr('line_spacing'),
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<double>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                          value: 0.92,
                          label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(tr('spacing_tight')))),
                      ButtonSegment(
                          value: 1.0,
                          label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(tr('spacing_normal')))),
                      ButtonSegment(
                          value: 1.18,
                          label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(tr('spacing_wide')))),
                    ],
                    selected: {
                      _closest(app.lineSpacing, const [0.92, 1.0, 1.18])
                    },
                    onSelectionChanged: (s) => app.setLineSpacing(s.first),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static double _closest(double value, List<double> options) {
    var best = options.first;
    var bestDist = (value - best).abs();
    for (final o in options.skip(1)) {
      final d = (value - o).abs();
      if (d < bestDist) {
        best = o;
        bestDist = d;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final app = AppState.instance;
    final paragraphs = _paragraphs();
    final image = article.imageUrl ?? '';
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final spacing = app.lineSpacing;
        return Scaffold(
          appBar: AppBar(
            title: Text(app.sourceLabel(article)),
            actions: [
              IconButton(
                tooltip: tr('reader_typography'),
                icon: const Icon(Icons.text_fields),
                onPressed: () => _showTypographySheet(context),
              ),
              IconButton(
                tooltip: tr('menu_open'),
                icon: const Icon(Icons.open_in_browser),
                onPressed: () => app.openInBrowser(article.link),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(
                20, 8, 20, 40 + MediaQuery.paddingOf(context).bottom),
            children: [
              Text(article.title,
                  style: text.headlineSmall!.copyWith(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      height: 1.25 * spacing)),
              const SizedBox(height: 8),
              Text('${app.sourceLabel(article)} · ${timeAgo(article.published)}',
                  style: text.bodySmall!
                      .copyWith(color: theme.colorScheme.onSurfaceVariant)),
              if (image.isNotEmpty) ...[
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(image,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                ),
              ],
              const SizedBox(height: 16),
              for (final p in paragraphs)
                Padding(
                  padding: EdgeInsets.only(bottom: 14 * spacing),
                  child: Text(p,
                      style: text.bodyLarge!.copyWith(
                          fontSize: 17, height: 1.55 * spacing)),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => app.openInBrowser(article.link),
                icon: const Icon(Icons.open_in_browser),
                label: Text(tr('menu_open')),
              ),
            ],
          ),
        );
      },
    );
  }
}
