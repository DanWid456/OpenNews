import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../l10n.dart';
import '../models.dart';
import '../screens/reader.dart';
import '../screens/related.dart';

const Color kReadGreen = Color(0xFF2E9E5B);

String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return tr('time_now');
  if (d.inMinutes < 60) return tr('time_min', {'n': d.inMinutes});
  if (d.inHours < 24) return tr('time_h', {'n': d.inHours});
  if (d.inDays < 7) return tr('time_d', {'n': d.inDays});
  return '${t.day}.${t.month}.${t.year}';
}

/// Öffnet die Leseansicht (bei Volltext im Feed) oder den In-App-Browser.
Future<void> openArticle(BuildContext context, Article a) async {
  final app = AppState.instance;
  await app.markRead(a);
  if (!context.mounted) return;
  if (a.hasFullText) {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ReaderScreen(article: a)));
  } else {
    await app.openInBrowser(a.link);
  }
}

Future<void> shareArticle(Article a) async {
  try {
    await SharePlus.instance
        .share(ShareParams(text: '${a.title}\n${a.link}', subject: a.title));
  } catch (_) {}
}

Future<void> showBundledSources(
    BuildContext context, Article primary, List<Article> duplicates) async {
  final app = AppState.instance;
  final theme = Theme.of(context);
  final all = [primary, ...duplicates];
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheet).height * 0.65,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text(
                tr('bundled_title'),
                style: theme.textTheme.titleMedium!
                    .copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const Divider(),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: all.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (_, i) {
                  final a = all[i];
                  return ListTile(
                    title: Text(
                      a.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge!
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                        '${app.sourceLabel(a)} · ${timeAgo(a.published)}'),
                    trailing: a.isRead ? const ReadMark() : null,
                    onTap: () {
                      Navigator.pop(sheet);
                      openArticle(context, a);
                    },
                    onLongPress: () {
                      Navigator.pop(sheet);
                      showArticleMenu(context, a);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showArticleMenu(BuildContext context, Article a) async {
  final app = AppState.instance;
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading:
                Icon(a.bookmarked ? Icons.bookmark : Icons.bookmark_border),
            title: Text(a.bookmarked ? tr('menu_unsave') : tr('menu_save')),
            onTap: () {
              Navigator.pop(sheet);
              app.toggleBookmark(a);
            },
          ),
          ListTile(
            leading: const Icon(Icons.share_outlined),
            title: Text(tr('menu_share')),
            onTap: () {
              Navigator.pop(sheet);
              shareArticle(a);
            },
          ),
          ListTile(
            leading: const Icon(Icons.dynamic_feed_outlined),
            title: Text(tr('menu_more')),
            onTap: () {
              Navigator.pop(sheet);
              navigator.push(MaterialPageRoute(
                  builder: (_) => RelatedScreen(article: a)));
            },
          ),
          // Nur sinnvoll, wenn ein Tipp die Leseansicht öffnet.
          if (a.hasFullText)
            ListTile(
              leading: const Icon(Icons.open_in_browser),
              title: Text(tr('menu_open')),
              onTap: () {
                Navigator.pop(sheet);
                app.markRead(a);
                app.openInBrowser(a.link);
              },
            ),
          ListTile(
            leading: const Icon(Icons.visibility_off_outlined),
            title: Text(tr('menu_report')),
            onTap: () async {
              Navigator.pop(sheet);
              await app.hideArticle(a);
              messenger.showSnackBar(SnackBar(
                content: Text(tr('reported')),
                action: SnackBarAction(
                    label: tr('undo'), onPressed: () => app.unhideArticle(a)),
              ));
            },
          ),
        ],
      ),
    ),
  );
}

/// Grüner Haken für gelesene Artikel.
class ReadMark extends StatelessWidget {
  const ReadMark({super.key});

  @override
  Widget build(BuildContext context) {
    return Icon(Icons.check_circle,
        size: 18, color: kReadGreen, semanticLabel: tr('read'));
  }
}

/// Chip für gebündelte Agentur-Duplikate anderer Quellen.
class _BundleChip extends StatelessWidget {
  final Article primary;
  final List<Article> duplicates;
  const _BundleChip(this.primary, this.duplicates);

  @override
  Widget build(BuildContext context) {
    if (duplicates.isEmpty) return const SizedBox.shrink();
    final app = AppState.instance;
    final scheme = Theme.of(context).colorScheme;
    final n = duplicates.length;
    final label = n == 1
        ? tr('more_sources_one')
        : tr('more_sources_many', {'n': n});
    final names = duplicates
        .map(app.sourceLabel)
        .toSet()
        .take(2)
        .join(', ');
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => showBundledSources(context, primary, duplicates),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: scheme.secondaryContainer.withAlpha(180),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.layers_outlined,
                  size: 14, color: scheme.onSecondaryContainer),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  names.isEmpty ? label : '$label · $names',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Zeile mit Quelle, Thema und Zeit; rechts der Gelesen-Haken.
class _Meta extends StatelessWidget {
  final Article article;
  final bool showCategory;
  final bool showRead;
  const _Meta(this.article, {this.showCategory = true, this.showRead = true});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final app = AppState.instance;
    final grey = theme.colorScheme.onSurfaceVariant;
    final catId = showCategory ? app.firstCategory(article) : null;
    final base = theme.textTheme.bodySmall!.copyWith(color: grey);
    final line = Text.rich(
      TextSpan(children: [
        TextSpan(
          text: app.sourceLabel(article),
          style: base.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface),
        ),
        if (catId != null) TextSpan(text: ' · ${tr('cat_$catId')}'),
        TextSpan(text: ' · ${timeAgo(article.published)}'),
        if (article.status == PaywallStatus.unclear)
          TextSpan(text: ' · ${tr('unverified')}'),
      ]),
      style: base,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    return Row(
      children: [
        Expanded(child: line),
        if (showRead && article.isRead) ...[
          const SizedBox(width: 8),
          const ReadMark(),
        ],
      ],
    );
  }
}

class _Thumb extends StatelessWidget {
  final String? url;
  final double? width;
  final double height;
  final double radius;
  const _Thumb(this.url,
      {this.width, required this.height, required this.radius});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = Container(
      width: width,
      height: height,
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(Icons.image_outlined, color: scheme.onSurfaceVariant),
    );
    final u = url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: (u == null || u.isEmpty)
          ? placeholder
          : Image.network(
              u,
              width: width,
              height: height,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => placeholder,
            ),
    );
  }
}

/// Die Titelfarbe bleibt immer gleich; gelesen zeigt nur der grüne Haken.
TextStyle _titleStyle(BuildContext context, TextStyle base) => base.copyWith(
      fontWeight: FontWeight.w600,
      color: Theme.of(context).colorScheme.onSurface,
    );

/// Ansicht 1: nur Titel, sehr dicht.
class CompactTile extends StatelessWidget {
  final Article article;
  final List<Article> duplicates;
  const CompactTile(this.article, {this.duplicates = const [], super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppState.instance;
    return InkWell(
      onTap: () => openArticle(context, article),
      onLongPress: () => showArticleMenu(context, article),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(article.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _titleStyle(
                    context,
                    text.bodyLarge!.copyWith(
                        fontSize: 15 * app.textScale,
                        height: 1.33 * app.lineSpacing))),
            const SizedBox(height: 4),
            _Meta(article),
            _BundleChip(article, duplicates),
          ],
        ),
      ),
    );
  }
}

/// Ansicht 2: Vorschaubild vorne, Titel und Quelle daneben.
class MagazineTile extends StatelessWidget {
  final Article article;
  final List<Article> duplicates;
  const MagazineTile(this.article, {this.duplicates = const [], super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppState.instance;
    return InkWell(
      onTap: () => openArticle(context, article),
      onLongPress: () => showArticleMenu(context, article),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Thumb(article.imageUrl, width: 88, height: 88, radius: 8),
                const SizedBox(width: 12),
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 88),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(article.title,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: _titleStyle(
                                context,
                                text.bodyLarge!.copyWith(
                                    fontSize: 16 * app.textScale,
                                    height: 1.31 * app.lineSpacing))),
                        const SizedBox(height: 6),
                        _Meta(article, showCategory: false),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            _BundleChip(article, duplicates),
          ],
        ),
      ),
    );
  }
}

/// Ansicht 3: grosszügige Karte mit grossem Bild und Anriss.
class CardTile extends StatelessWidget {
  final Article article;
  final List<Article> duplicates;
  const CardTile(this.article, {this.duplicates = const [], super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final app = AppState.instance;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openArticle(context, article),
          onLongPress: () => showArticleMenu(context, article),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if ((article.imageUrl ?? '').isNotEmpty)
                _Thumb(article.imageUrl, height: 184, radius: 0),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Meta(article, showRead: false),
                    const SizedBox(height: 6),
                    Text(article.title,
                        style: _titleStyle(
                            context,
                            text.titleLarge!.copyWith(
                                fontSize: 20 * app.textScale,
                                height: 1.25 * app.lineSpacing))),
                    if (article.summary.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(article.summary,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyMedium!.copyWith(
                              fontSize: 14 * app.textScale,
                              height: 1.42 * app.lineSpacing,
                              color: theme.colorScheme.onSurfaceVariant)),
                    ],
                    _BundleChip(article, duplicates),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4, right: 12, bottom: 2),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: article.bookmarked
                          ? tr('menu_unsave')
                          : tr('menu_save'),
                      icon: Icon(article.bookmarked
                          ? Icons.bookmark
                          : Icons.bookmark_border),
                      onPressed: () => app.toggleBookmark(article),
                    ),
                    IconButton(
                      tooltip: tr('menu_share'),
                      icon: const Icon(Icons.share_outlined),
                      onPressed: () => shareArticle(article),
                    ),
                    IconButton(
                      tooltip: tr('more'),
                      icon: const Icon(Icons.more_horiz),
                      onPressed: () => showArticleMenu(context, article),
                    ),
                    const Spacer(),
                    if (article.isRead) const ReadMark(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Baut die Kachel passend zur gewählten Ansicht (0 kompakt, 1 Magazin,
/// 2 Karten).
Widget articleTile(Article a, int viewMode,
    {List<Article> duplicates = const []}) {
  switch (viewMode) {
    case 0:
      return CompactTile(a, duplicates: duplicates, key: ValueKey(a.link));
    case 2:
      return CardTile(a, duplicates: duplicates, key: ValueKey(a.link));
    default:
      return MagazineTile(a, duplicates: duplicates, key: ValueKey(a.link));
  }
}
