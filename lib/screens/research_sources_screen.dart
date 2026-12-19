/// Research and Sources: aggregated screen. Search field +
/// section chips, "বিশ্বস্ত উৎসসমূহ" list built from real `sources`
/// across editions (publication names), each linking via
/// url_launcher. The section chips are wired: a publication is
/// listed under a section only when it is cited by a story in that
/// section. Access tags on boards ("পূর্ণপাঠ" / "শুধু শিরোনাম") are
/// SAMPLE, labelled as such.
library;

import 'package:flutter/material.dart';

import '../data/sections.dart';
import '../data/strings.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import 'hub_widgets.dart';

class ResearchSourcesScreen extends StatefulWidget {
  final AppState state;

  const ResearchSourcesScreen({super.key, required this.state});

  @override
  State<ResearchSourcesScreen> createState() => _ResearchSourcesScreenState();
}

class _ResearchSourcesScreenState extends State<ResearchSourcesScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';
  int _filter = 0;

  static const _filterSections = [null, 'Bangladesh', 'World'];

  @override
  void initState() {
    super.initState();
    // The field only reports submission, so the listener keeps the
    // list filtering live as the user types (and clears it on clear).
    _controller.addListener(() {
      if (_controller.text != _query) {
        setState(() => _query = _controller.text);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final lang = state.lang;
    // Aggregate real sources across editions: publication -> (count,
    // one sample URL, sections that cite it).
    final pubs = <String, ({int count, String? url, Set<String> sections})>{};
    for (final e in state.editions) {
      for (final s in e.stories) {
        for (final src in s.sources) {
          final name = src.publication.trim();
          if (name.isEmpty) continue;
          final prev = pubs[name];
          pubs[name] = (
            count: (prev?.count ?? 0) + 1,
            url: prev?.url ?? src.url,
            sections: {...(prev?.sections ?? {}), sectionFor(s.category)},
          );
        }
      }
      for (final src in e.sources) {
        final name = src.publication.trim();
        if (name.isEmpty) continue;
        final prev = pubs[name];
        pubs[name] = (
          count: (prev?.count ?? 0) + 1,
          url: prev?.url ?? src.url,
          sections: {...(prev?.sections ?? {})},
        );
      }
    }
    final entries = pubs.entries.toList()
      ..sort((a, b) => b.value.count.compareTo(a.value.count));
    final q = _query.trim().toLowerCase();
    final filterSection = _filterSections[_filter];
    final filtered = entries
        .where((e) =>
            (q.isEmpty || e.key.toLowerCase().contains(q)) &&
            (filterSection == null || e.value.sections.contains(filterSection)))
        .toList();
    final filters = [
      state.t('all'),
      sectionName('Bangladesh', lang),
      sectionName('World', lang),
    ];
    final brightness = Theme.of(context).brightness;
    return Scaffold(
      appBar: NirjasAppBar(
          title: lang == 'bn' ? 'গবেষণা ও সূত্র' : 'Research and Sources'),
      body: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.s12,
                AppSpacing.screen,
                0,
              ),
              child: NirjasSearchField(
                controller: _controller,
                hintText: lang == 'bn' ? 'উৎস খুঁজুন' : 'Search sources',
                onSubmitted: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            FilterChips(
              labels: filters,
              selected: _filter,
              onSelected: (i) => setState(() => _filter = i),
            ),
            const SizedBox(height: AppSpacing.s8),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
              child: Text(
                lang == 'bn' ? 'বিশ্বস্ত উৎসসমূহ' : 'Trusted sources',
                style: AppType.label.copyWith(
                  color: AppColors.inkFor(brightness),
                ),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? EmptyState(icon: Icons.link, body: state.t('noResults'))
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s16),
                      itemCount: filtered.length,
                      itemBuilder: (context, i) {
                        final entry = filtered[i];
                        final url = entry.value.url;
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap:
                                url != null ? () => openExternalUrl(url) : null,
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.screen,
                                    vertical: AppSpacing.s12,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.public_outlined,
                                          size: AppIconSizes.standard,
                                          color:
                                              AppColors.accentFor(brightness)),
                                      const SizedBox(width: AppSpacing.s12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              entry.key,
                                              style:
                                                  AppType.bodyStrong.copyWith(
                                                color: AppColors.inkFor(
                                                    brightness),
                                              ),
                                            ),
                                            const SizedBox(
                                                height: AppSpacing.s4),
                                            Text(
                                              storyDigits(
                                                lang == 'bn'
                                                    ? '${entry.value.count} বার উদ্ধৃত'
                                                    : '${entry.value.count} citations',
                                                lang,
                                              ),
                                              style: AppType.caption.copyWith(
                                                color: AppColors.secondaryFor(
                                                    brightness),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SampleBadge(),
                                      const SizedBox(width: AppSpacing.s8),
                                      Icon(Icons.open_in_new,
                                          size: AppIconSizes.small,
                                          color: AppColors.secondaryFor(
                                              brightness)),
                                    ],
                                  ),
                                ),
                                Divider(
                                  height: 1,
                                  indent: AppSpacing.screen,
                                  endIndent: AppSpacing.screen,
                                  color: AppColors.hairlineFor(brightness),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                0,
                AppSpacing.screen,
                AppSpacing.s12,
              ),
              child: SampleNote(lang == 'bn'
                  ? 'পূর্ণপাঠ / শুধু শিরোনাম ট্যাগ বোর্ডের নমুনা। কোন উৎসে কী পাওয়া যায়, তা এখনও তথ্যে নেই।'
                  : 'Full text / headline only tags are board samples. The data does not yet say what each source offers.'),
            ),
          ],
        ),
      ),
    );
  }
}
