import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n.dart';
import '../models.dart';
import '../widgets/feed_dialogs.dart';
import '../widgets/pickers.dart';

/// Alle Feeds mit Thema und Paywall-Quote. Der Schalter schaltet einen Feed
/// ein oder aus; ein Tipp auf den Namen öffnet Name und Thema.
class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key});

  Widget _paywallBadge(BuildContext context, int percent) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final Color bg;
    final Color fg;
    final Color border;
    if (percent <= 15) {
      bg = dark ? const Color(0xFF143D24) : const Color(0xFFDDF3E4);
      fg = dark ? const Color(0xFF9BE5B4) : const Color(0xFF0E5A2A);
      border = dark ? const Color(0xFF2B6B42) : const Color(0xFF9AD3AE);
    } else if (percent < 50) {
      bg = dark ? const Color(0xFF472D06) : const Color(0xFFFFECC7);
      fg = dark ? const Color(0xFFFFD180) : const Color(0xFF7A4100);
      border = dark ? const Color(0xFF7A5012) : const Color(0xFFE6B566);
    } else {
      bg = dark ? const Color(0xFF531817) : const Color(0xFFFDE2E1);
      fg = dark ? const Color(0xFFFFB4AB) : const Color(0xFF8C1D18);
      border = dark ? const Color(0xFF8C2D2B) : const Color(0xFFE59894);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border),
      ),
      child: Text(
        tr('stats_badge', {'q': percent}),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: fg,
          height: 1.25,
        ),
      ),
    );
  }

  Widget _domainBadge(BuildContext context, DomainWarning warning) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = warning.isHardPaywall
        ? (dark ? const Color(0xFF531817) : const Color(0xFFFDE2E1))
        : (dark ? const Color(0xFF3E3008) : const Color(0xFFFFF3CD));
    final fg = warning.isHardPaywall
        ? (dark ? const Color(0xFFFFB4AB) : const Color(0xFF8C1D18))
        : (dark ? const Color(0xFFFFE082) : const Color(0xFF6B4800));
    final border = warning.isHardPaywall
        ? (dark ? const Color(0xFF8C2D2B) : const Color(0xFFE59894))
        : (dark ? const Color(0xFF705814) : const Color(0xFFE5C97B));
    final label =
        warning.isHardPaywall ? tr('badge_hard_paywall') : tr('badge_pur');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: fg,
          height: 1.25,
        ),
      ),
    );
  }

  Widget _subtitle(BuildContext context, FeedEntry e, SourceStats? s) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final warning = AppState.instance.domainWarningFor(e.url);
    final cat = e.categories.isEmpty ? null : tr('cat_${e.categories.first}');
    final catStyle = text.bodySmall!.copyWith(
      color: scheme.onSurface.withAlpha(204),
      fontWeight: FontWeight.w500,
    );

    final Widget statusRow;
    if (e.unfiltered) {
      statusRow = Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            tr('filter_off'),
            style: text.bodySmall!.copyWith(color: scheme.onSurface),
          ),
          if (warning != null) _domainBadge(context, warning),
        ],
      );
    } else if (s == null || s.total == 0) {
      statusRow = Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            tr('stats_none'),
            style: text.bodySmall!
                .copyWith(color: scheme.onSurface.withAlpha(185)),
          ),
          if (warning != null) _domainBadge(context, warning),
        ],
      );
    } else {
      statusRow = Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _paywallBadge(context, s.paywallPercent),
          if (warning != null) _domainBadge(context, warning),
          Text(
            tr('stats_counts', {'f': s.free, 'p': s.paywall, 'u': s.unclear}),
            style: text.bodySmall!.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (cat != null) ...[
            Text(cat, style: catStyle),
            const SizedBox(height: 4),
          ],
          statusRow,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final all = app.entries;
        final own = all
            .where((e) => !e.isCustom && e.source.country == app.country)
            .toList();
        final other = all
            .where((e) => !e.isCustom && e.source.country != app.country)
            .toList();
        final custom = all.where((e) => e.isCustom).toList();

        Widget tile(FeedEntry e) => ListTile(
              title: Text(
                e.listName,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              subtitle: _subtitle(context, e, app.stats[e.url]),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              onTap: () => showDialog<void>(
                  context: context,
                  builder: (_) => EditFeedDialog(entry: e)),
              trailing: Switch(
                value: e.enabled,
                onChanged: (v) => app.setFeedEnabled(e.url, v),
              ),
            );

        return Scaffold(
          appBar: AppBar(title: Text(tr('nav_sources'))),
          floatingActionButton: FloatingActionButton(
            tooltip: tr('add_feed'),
            onPressed: () => showAddFeed(context),
            child: const Icon(Icons.add),
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Text(
                  '${tr('sources_hint')}\n\n${tr('sources_widget')}',
                  style: text.bodyMedium!.copyWith(
                    fontSize: 14,
                    height: 1.4,
                    color: scheme.onSurface.withAlpha(215),
                  ),
                ),
              ),
              if (all.isEmpty) ListTile(title: Text(tr('err_no_sources'))),
              if (own.isNotEmpty) SectionHeader(tr('src_own_country')),
              for (final e in own) tile(e),
              if (other.isNotEmpty) SectionHeader(tr('src_other')),
              for (final e in other) tile(e),
              if (custom.isNotEmpty) SectionHeader(tr('src_custom')),
              for (final e in custom) tile(e),
            ],
          ),
        );
      },
    );
  }
}
