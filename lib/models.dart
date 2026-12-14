import 'dart:convert';

/// Prüfstatus eines Artikels. Die Reihenfolge ist Teil des DB-Formats.
enum PaywallStatus { unchecked, free, paywall, unclear, hidden }

List<String> _strList(dynamic v) =>
    v is List ? v.map((e) => e.toString()).toList() : <String>[];

class PaywallRules {
  final List<String> urlContains;
  final List<String> titlePrefixes;
  final List<String> textContains;
  final List<String> htmlContains;

  const PaywallRules({
    this.urlContains = const [],
    this.titlePrefixes = const [],
    this.textContains = const [],
    this.htmlContains = const [],
  });

  factory PaywallRules.fromJson(dynamic j) {
    if (j is! Map) return const PaywallRules();
    return PaywallRules(
      urlContains: _strList(j['urlContains']),
      titlePrefixes: _strList(j['titlePrefixes']),
      textContains: _strList(j['textContains']),
      htmlContains: _strList(j['htmlContains']),
    );
  }

  PaywallRules merge(PaywallRules o) => PaywallRules(
        urlContains: [...urlContains, ...o.urlContains],
        titlePrefixes: [...titlePrefixes, ...o.titlePrefixes],
        textContains: [...textContains, ...o.textContains],
        htmlContains: [...htmlContains, ...o.htmlContains],
      );
}

class FeedDef {
  final String url;
  final List<String> categories;
  const FeedDef(this.url, this.categories);
}

class NewsSource {
  final String id;
  final String name;
  final String country;
  final String language;
  final PaywallRules rules;
  final List<FeedDef> feeds;
  final bool isCustom;

  /// Nur bei eigenen Feeds: alle Beiträge ohne Paywall-Prüfung anzeigen.
  final bool unfiltered;

  /// Quelle ohne Bezahlschranke, deren Seiten sich nicht prüfen lassen
  /// (`paywallFree` in feeds.json): Artikel gelten ohne Tiefenprüfung als frei.
  final bool paywallFree;

  /// Quelle mit häufiger Bezahlschranke (`optional` in feeds.json): wird
  /// angeboten, ist aber von Haus aus ausgeschaltet.
  final bool optional;

  const NewsSource({
    required this.id,
    required this.name,
    required this.country,
    required this.language,
    required this.rules,
    required this.feeds,
    this.isCustom = false,
    this.unfiltered = false,
    this.paywallFree = false,
    this.optional = false,
  });
}

class FeedCatalog {
  final int schemaVersion;
  final int version;
  final PaywallRules generic;
  final List<NewsSource> sources;

  /// Zusätzliche Link-Bestandteile für Video-Beiträge.
  final List<String> videoUrlContains;

  const FeedCatalog({
    required this.schemaVersion,
    required this.version,
    required this.generic,
    required this.sources,
    this.videoUrlContains = const [],
  });

  factory FeedCatalog.empty() => const FeedCatalog(
      schemaVersion: 1, version: 0, generic: PaywallRules(), sources: []);

  /// Wirft [FormatException], wenn die Datei nicht brauchbar ist.
  static FeedCatalog parse(String text) {
    final j = jsonDecode(text);
    if (j is! Map) throw const FormatException('feeds.json: kein Objekt');
    final schema = j['schemaVersion'];
    final version = j['version'];
    final rawSources = j['sources'];
    if (schema is! int || version is! int || rawSources is! List) {
      throw const FormatException('feeds.json: Pflichtfelder fehlen');
    }
    final sources = <NewsSource>[];
    for (final s in rawSources) {
      if (s is! Map) continue;
      final id = s['id']?.toString() ?? '';
      final rawFeeds = s['feeds'];
      if (id.isEmpty || rawFeeds is! List) continue;
      final feeds = <FeedDef>[];
      for (final f in rawFeeds) {
        if (f is! Map) continue;
        final url = f['url']?.toString() ?? '';
        if (!url.startsWith('http')) continue;
        feeds.add(FeedDef(url, _strList(f['categories'])));
      }
      if (feeds.isEmpty) continue;
      sources.add(NewsSource(
        id: id,
        name: s['name']?.toString() ?? id,
        country: (s['country']?.toString() ?? '').toUpperCase(),
        language: (s['language']?.toString() ?? '').toLowerCase(),
        rules: PaywallRules.fromJson(s['paywall']),
        feeds: feeds,
        paywallFree: s['paywallFree'] == true,
        optional: s['optional'] == true,
      ));
    }
    if (sources.isEmpty) {
      throw const FormatException('feeds.json: keine gültigen Quellen');
    }
    return FeedCatalog(
      schemaVersion: schema,
      version: version,
      generic: PaywallRules.fromJson(j['generic']),
      sources: sources,
      videoUrlContains: j['generic'] is Map
          ? _strList((j['generic'] as Map)['videoUrlContains'])
          : const [],
    );
  }
}

class CustomFeed {
  final String url;
  final String title;
  final String category;
  final bool unfiltered;
  const CustomFeed(this.url, this.title, this.category, this.unfiltered);

  String get sourceId => 'custom:$url';

  NewsSource toSource() => NewsSource(
        id: sourceId,
        name: title,
        country: '',
        language: '',
        rules: const PaywallRules(),
        feeds: [
          FeedDef(url, [category])
        ],
        isCustom: true,
        unfiltered: unfiltered,
      );
}

class Article {
  final String link;
  final String sourceId;
  final String sourceName;
  final String title;
  final String summary;
  final String? imageUrl;

  /// Volltext aus dem Feed (HTML), falls der Feed ihn mitliefert.
  final String? content;
  final List<String> categories;

  /// Adressen aller Feeds, in denen der Artikel vorkam.
  final List<String> feedUrls;
  final DateTime published;
  final PaywallStatus status;
  final bool isRead;
  final bool bookmarked;

  /// Der Beitrag ist hauptsächlich ein Video.
  final bool isVideo;

  const Article({
    required this.link,
    required this.feedUrls,
    required this.sourceId,
    required this.sourceName,
    required this.title,
    required this.summary,
    required this.categories,
    required this.published,
    required this.status,
    this.imageUrl,
    this.content,
    this.isRead = false,
    this.bookmarked = false,
    this.isVideo = false,
  });

  bool get hasFullText => (content ?? '').length > 1500;

  Map<String, Object?> toMap() => {
        'link': link,
        'sourceId': sourceId,
        'sourceName': sourceName,
        'title': title,
        'summary': summary,
        'imageUrl': imageUrl,
        'content': content,
        'categories': categories.join(','),
        'feedUrl': '\n${feedUrls.join('\n')}\n',
        'published': published.millisecondsSinceEpoch,
        'status': status.index,
        'isRead': isRead ? 1 : 0,
        'bookmarked': bookmarked ? 1 : 0,
        'isVideo': isVideo ? 1 : 0,
      };

  factory Article.fromMap(Map<String, Object?> m) {
    final st = (m['status'] as int?) ?? 0;
    final cats = (m['categories'] as String?) ?? '';
    return Article(
      link: m['link'] as String,
      feedUrls: ((m['feedUrl'] as String?) ?? '')
          .split('\n')
          .where((s) => s.isNotEmpty)
          .toList(),
      sourceId: (m['sourceId'] as String?) ?? '',
      sourceName: (m['sourceName'] as String?) ?? '',
      title: (m['title'] as String?) ?? '',
      summary: (m['summary'] as String?) ?? '',
      imageUrl: m['imageUrl'] as String?,
      content: m['content'] as String?,
      categories: cats.isEmpty ? <String>[] : cats.split(','),
      published: DateTime.fromMillisecondsSinceEpoch(
          (m['published'] as int?) ?? 0),
      status: PaywallStatus.values[
          (st < 0 || st >= PaywallStatus.values.length) ? 0 : st],
      isRead: ((m['isRead'] as int?) ?? 0) == 1,
      bookmarked: ((m['bookmarked'] as int?) ?? 0) == 1,
      isVideo: ((m['isVideo'] as int?) ?? 0) == 1,
    );
  }
}

/// Ein Feed, wie er in der App erscheint: Katalog- oder eigener Feed samt
/// den Anpassungen des Nutzers (Name, Thema, ein/aus).
class FeedEntry {
  final NewsSource source;
  final FeedDef feed;

  /// Kurzer Name für die Artikelliste.
  final String label;

  /// Name in der Quellenliste.
  final String listName;
  final List<String> categories;
  final bool enabled;

  /// Alle Beiträge ohne Paywall-Prüfung anzeigen (z. B. bei eigenem Abo).
  final bool unfiltered;

  const FeedEntry({
    required this.source,
    required this.feed,
    required this.label,
    required this.listName,
    required this.categories,
    required this.enabled,
    required this.unfiltered,
  });

  String get url => feed.url;
  bool get isCustom => source.isCustom;
}

class FeedSuggestion {
  final String title;
  final String url;
  const FeedSuggestion(this.title, this.url);
}

/// Zähler pro Feed für die Paywall-Quote.
class SourceStats {
  int free = 0;
  int paywall = 0;
  int unclear = 0;

  int get total => free + paywall + unclear;
  int get paywallPercent => total == 0 ? 0 : (paywall * 100 / total).round();
}

/// Ein Artikel im Feed, optional mit gebündelten Duplikaten anderer Quellen.
class FeedItem {
  final Article primary;
  final List<Article> duplicates;
  const FeedItem(this.primary, [this.duplicates = const []]);
}

/// Hinweis zu einer Website aus `rules.json` (PUR-Abo / harte Paywall).
class DomainWarning {
  final String domain;
  final bool isPur;
  final bool isHardPaywall;

  const DomainWarning({
    required this.domain,
    required this.isPur,
    required this.isHardPaywall,
  });

  bool get hasAny => isPur || isHardPaywall;
}

/// Remote aktualisierbare Domain-Regeln (`assets/rules.json`):
/// PUR-Abo-/Cookie-Paywall-Domains, harte Paywalls und Verlags-Paywall-Regeln.
class DomainRuleSet {
  final int schemaVersion;
  final int version;
  final Set<String> purDomains;
  final Set<String> hardPaywallDomains;
  final Map<String, PaywallRules> domainRules;

  const DomainRuleSet({
    required this.schemaVersion,
    required this.version,
    required this.purDomains,
    required this.hardPaywallDomains,
    required this.domainRules,
  });

  factory DomainRuleSet.empty() => const DomainRuleSet(
        schemaVersion: 1,
        version: 0,
        purDomains: <String>{},
        hardPaywallDomains: <String>{},
        domainRules: <String, PaywallRules>{},
      );

  static String? normalizeHost(String raw) {
    var s = raw.trim().toLowerCase();
    if (s.isEmpty || s.contains(' ')) return null;
    if (!s.contains('://')) s = 'https://$s';
    final host = Uri.tryParse(s)?.host.toLowerCase() ?? '';
    if (host.isEmpty || !host.contains('.')) return null;
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  static Iterable<String> _candidates(String host) sync* {
    var current = host;
    while (current.contains('.')) {
      yield current;
      final dot = current.indexOf('.');
      if (dot < 0) break;
      current = current.substring(dot + 1);
    }
  }

  DomainWarning? warningFor(String urlOrInput) {
    final host = normalizeHost(urlOrInput);
    if (host == null) return null;
    String? matched;
    var isPur = false;
    var isHard = false;
    for (final c in _candidates(host)) {
      if (purDomains.contains(c)) {
        isPur = true;
        matched ??= c;
      }
      if (hardPaywallDomains.contains(c)) {
        isHard = true;
        matched ??= c;
      }
    }
    if (!isPur && !isHard) return null;
    return DomainWarning(
      domain: matched ?? host,
      isPur: isPur,
      isHardPaywall: isHard,
    );
  }

  PaywallRules rulesForUrl(String url) {
    final host = normalizeHost(url);
    if (host == null) return const PaywallRules();
    for (final c in _candidates(host)) {
      final rules = domainRules[c];
      if (rules != null) return rules;
    }
    return const PaywallRules();
  }

  static DomainRuleSet parse(String text) {
    final j = jsonDecode(text);
    if (j is! Map) throw const FormatException('rules.json: kein Objekt');
    final schema = j['schemaVersion'];
    final version = j['version'];
    if (schema is! int || version is! int) {
      throw const FormatException('rules.json: Pflichtfelder fehlen');
    }
    final pur = <String>{
      for (final s in _strList(j['purDomains']))
        if (normalizeHost(s) != null) normalizeHost(s)!,
    };
    final hard = <String>{
      for (final s in _strList(j['hardPaywallDomains']))
        if (normalizeHost(s) != null) normalizeHost(s)!,
    };
    final rules = <String, PaywallRules>{};
    final rawRules = j['domainRules'];
    if (rawRules is Map) {
      rawRules.forEach((k, v) {
        final host = normalizeHost(k.toString());
        if (host != null && v is Map) {
          rules[host] = PaywallRules.fromJson(v);
        }
      });
    }
    return DomainRuleSet(
      schemaVersion: schema,
      version: version,
      purDomains: pur,
      hardPaywallDomains: hard,
      domainRules: rules,
    );
  }
}
