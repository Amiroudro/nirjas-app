/// Full-screen Concept Chain view (Rudro, 2026-11-27).
///
/// Phase 3 (2026-11-27, Group 6): guide §9.11 vertical flow, no
/// page-level decoration. Title follows the UI language (§5); the
/// other language's name sits under the headline as a small caption
/// (§6.2). All type from [AppType], all spacing from [AppSpacing].
///
/// Reachable from Learn and from the "Open full chain" button on the
/// story page's [ConceptChainSection]. Same constructor pattern as
/// the section: (edition, story, state), with optional [index],
/// [allEditions] and [chain]. The coordinator wires it in; this file
/// only builds the screen.
library;

import 'package:flutter/material.dart';

import '../data/concept_chains.dart';
import '../data/link_index.dart';
import '../models.dart';
import '../state/app_state.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_header.dart';
import '../widgets/concept_chain_section.dart';

class ConceptChainScreen extends StatelessWidget {
  final Edition edition;
  final Story story;
  final AppState state;
  final LinkIndex? index;
  final List<Edition>? allEditions;
  final ConceptChain? chain;

  const ConceptChainScreen({
    super.key,
    required this.edition,
    required this.story,
    required this.state,
    this.index,
    this.allEditions,
    this.chain,
  });

  @override
  Widget build(BuildContext context) {
    final lang = state.lang;
    final isBn = lang == 'bn';
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.inkFor(brightness);
    final muted = AppColors.secondaryFor(brightness);
    return Scaffold(
      appBar: NirjasAppBar(title: isBn ? 'ধারণা শৃঙ্খল' : 'Concept Chain'),
      body: SafeArea(
        top: false,
        bottom: true,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                story.headline,
                style: AppType.headline.copyWith(color: ink),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                // §6.2: the English gloss as a small caption.
                isBn ? 'Concept Chain' : 'ধারণা শৃঙ্খল',
                style: AppType.caption.copyWith(color: muted),
              ),
              const SizedBox(height: AppSpacing.s12),
              ConceptChainSection(
                edition: edition,
                story: story,
                state: state,
                index: index,
                allEditions: allEditions,
                chain: chain,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
