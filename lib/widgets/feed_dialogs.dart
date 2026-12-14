import 'package:flutter/material.dart';

import '../app_state.dart';
import '../config.dart';
import '../l10n.dart';
import '../models.dart';
import 'pickers.dart';

/// Hinweis auf Pro mit Kaufmöglichkeit.
Future<void> showProDialog(BuildContext context) async {
  final app = AppState.instance;
  final messenger = ScaffoldMessenger.of(context);
  if (!app.pro.storeAvailable || app.pro.product == null) {
    await app.pro.refreshStore();
  }
  if (!context.mounted) return;
  final price = app.pro.priceLabel;
  final pending = app.pro.pending;
  final parts = <String>[
    tr('pro_dialog', {'m': kFreeCustomFeeds}),
    if (price.isNotEmpty) tr('price', {'p': price}),
    if (pending) tr('pro_pending'),
  ];
  await showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(tr('pro_unlock')),
      content: Text(parts.join('\n\n')),
      actions: [
        TextButton(
          onPressed: () async {
            Navigator.pop(dialog);
            await app.pro.restore();
            messenger
                .showSnackBar(SnackBar(content: Text(tr('pro_restoring'))));
          },
          child: Text(tr('pro_restore')),
        ),
        FilledButton(
          onPressed: pending
              ? null
              : () async {
                  Navigator.pop(dialog);
                  final started = await app.pro.buy();
                  if (!started) {
                    messenger.showSnackBar(
                        SnackBar(content: Text(tr('buy_failed'))));
                  }
                },
          child: Text(tr('buy')),
        ),
      ],
    ),
  );
}

/// Öffnet den Dialog für einen neuen eigenen Feed – oder den Pro-Hinweis,
/// wenn die Freigrenze erreicht ist.
Future<void> showAddFeed(BuildContext context) async {
  if (!AppState.instance.canAddFeed) {
    await showProDialog(context);
    return;
  }
  await showDialog<void>(
      context: context, builder: (_) => const AddFeedDialog());
}

/// Neuer eigener Feed: Adresse eingeben oder per Stichwort suchen.
class AddFeedDialog extends StatefulWidget {
  const AddFeedDialog({super.key});

  @override
  State<AddFeedDialog> createState() => _AddFeedDialogState();
}

class _AddFeedDialogState extends State<AddFeedDialog> {
  final app = AppState.instance;
  final queryController = TextEditingController();
  final titleController = TextEditingController();
  String category = 'top';
  bool unfiltered = false;
  bool saving = false;
  bool searching = false;
  String? error;
  List<FeedSuggestion>? suggestions;

  @override
  void dispose() {
    queryController.dispose();
    titleController.dispose();
    super.dispose();
  }

  bool get _isAddress {
    final q = queryController.text.trim();
    return q.startsWith('http') || q.contains('.');
  }

  Future<void> _search() async {
    setState(() {
      searching = true;
      error = null;
      suggestions = null;
    });
    final found = await app.suggestFeeds(queryController.text);
    if (!mounted) return;
    setState(() {
      searching = false;
      suggestions = found;
    });
  }

  void _pick(FeedSuggestion s) {
    setState(() {
      queryController.text = s.url;
      if (titleController.text.trim().isEmpty) titleController.text = s.title;
      suggestions = null;
    });
  }

  Future<void> _save() async {
    if (!_isAddress) {
      // Ein Stichwort ist noch keine Adresse – erst Vorschläge suchen.
      await _search();
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    final result = await app.addCustomFeed(
      url: queryController.text,
      title: titleController.text,
      category: category,
      unfiltered: unfiltered,
    );
    if (!mounted) return;
    if (result == null) {
      Navigator.pop(context);
    } else {
      setState(() {
        saving = false;
        error = result;
      });
    }
  }

  Widget _warningBox(BuildContext context, DomainWarning warning) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = warning.isHardPaywall
        ? (dark ? const Color(0xFF531817) : const Color(0xFFFDE2E1))
        : (dark ? const Color(0xFF472D06) : const Color(0xFFFFF3CD));
    final fg = warning.isHardPaywall
        ? (dark ? const Color(0xFFFFB4AB) : const Color(0xFF8C1D18))
        : (dark ? const Color(0xFFFFE082) : const Color(0xFF6B4800));
    final border = warning.isHardPaywall
        ? (dark ? const Color(0xFF8C2D2B) : const Color(0xFFE59894))
        : (dark ? const Color(0xFF7A5012) : const Color(0xFFE5C97B));
    final lines = <Widget>[];
    if (warning.isPur) {
      lines.add(Text(
        tr('warn_pur_title'),
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: fg),
      ));
      lines.add(const SizedBox(height: 2));
      lines.add(Text(
        tr('warn_pur_body', {'d': warning.domain}),
        style: TextStyle(fontSize: 12.5, color: fg, height: 1.35),
      ));
    }
    if (warning.isHardPaywall) {
      if (lines.isNotEmpty) lines.add(const SizedBox(height: 8));
      lines.add(Text(
        tr('warn_hard_title'),
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: fg),
      ));
      lines.add(const SizedBox(height: 2));
      lines.add(Text(
        tr('warn_hard_body', {'d': warning.domain}),
        style: TextStyle(fontSize: 12.5, color: fg, height: 1.35),
      ));
    }
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, size: 20, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: lines,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final found = suggestions;
    final busy = saving || searching;
    final warning = app.domainWarningFor(queryController.text);
    return AlertDialog(
      title: Text(tr('add_feed')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: queryController,
              keyboardType: TextInputType.url,
              autocorrect: false,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                labelText: tr('feed_query'),
                hintText: tr('feed_query_hint'),
                border: const OutlineInputBorder(),
                errorText: error,
                errorMaxLines: 3,
                suffixIcon: IconButton(
                  tooltip: tr('find'),
                  icon: const Icon(Icons.search),
                  onPressed: busy ? null : _search,
                ),
              ),
            ),
            if (warning != null) _warningBox(context, warning),
            if (searching)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 12),
                    Text(tr('searching')),
                  ],
                ),
              ),
            if (found != null && found.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(tr('no_suggestions')),
              ),
            if (found != null)
              for (final s in found)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.rss_feed),
                  title: Text(s.title,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(s.url,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => _pick(s),
                ),
            const SizedBox(height: 12),
            TextField(
              controller: titleController,
              decoration: InputDecoration(
                labelText: tr('name_optional'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            CategoryDropdown(
              value: category,
              onChanged: (v) => setState(() => category = v),
            ),
            const SizedBox(height: 4),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(tr('unfiltered_check')),
              subtitle: Text(tr('unfiltered_sub')),
              value: unfiltered,
              onChanged: (v) => setState(() => unfiltered = v ?? false),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text(tr('cancel')),
        ),
        FilledButton(
          onPressed: busy ? null : _save,
          child: Text(saving ? tr('checking') : tr('save')),
        ),
      ],
    );
  }
}

/// Name und Thema eines Feeds anpassen, Paywall-Filter aus- oder
/// einschalten. Eigene Feeds lassen sich hier auch entfernen.
class EditFeedDialog extends StatefulWidget {
  final FeedEntry entry;
  const EditFeedDialog({super.key, required this.entry});

  @override
  State<EditFeedDialog> createState() => _EditFeedDialogState();
}

class _EditFeedDialogState extends State<EditFeedDialog> {
  final app = AppState.instance;
  late final CustomFeed? custom = widget.entry.isCustom
      ? app.customFeedByUrl(widget.entry.url)
      : null;
  late final nameController =
      TextEditingController(text: widget.entry.listName);
  late String category = widget.entry.categories.isEmpty
      ? 'top'
      : widget.entry.categories.first;
  late bool unfiltered = widget.entry.unfiltered;

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final e = widget.entry;
    final c = custom;
    if (c != null) {
      await app.updateCustomFeed(c,
          title: nameController.text,
          category: category,
          unfiltered: unfiltered);
    } else {
      // Unveränderter Vorgabename wird nicht als eigener Name gespeichert,
      // sonst stünde z. B. «SRF – Wirtschaft» statt «SRF» in der Artikelliste.
      final typed = nameController.text.trim();
      final untouched = typed == e.listName && e.label == e.source.name;
      await app.setFeedOverride(e.url,
          name: untouched ? '' : typed, category: category);
      if (unfiltered != e.unfiltered) {
        await app.setSourceUnfiltered(e.source.id, unfiltered);
      }
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = custom;
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(tr('edit_feed')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(
                labelText: tr('name'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            CategoryDropdown(
              value: category,
              onChanged: (v) => setState(() => category = v),
            ),
            const SizedBox(height: 4),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(tr('unfiltered_check')),
              subtitle: Text(c != null
                  ? tr('unfiltered_sub')
                  : tr('unfiltered_source_sub',
                      {'s': widget.entry.source.name})),
              value: unfiltered,
              onChanged: (v) => setState(() => unfiltered = v ?? false),
            ),
            if (c != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: scheme.error),
                  icon: const Icon(Icons.delete_outline),
                  label: Text(tr('delete_feed')),
                  onPressed: () async {
                    Navigator.pop(context);
                    await app.removeCustomFeed(c);
                  },
                ),
              ),
          ],
        ),
      ),
      actions: [
        if (c == null)
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await app.resetFeedOverride(widget.entry.url);
            },
            child: Text(tr('reset')),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('cancel')),
        ),
        FilledButton(onPressed: _save, child: Text(tr('save'))),
      ],
    );
  }
}
