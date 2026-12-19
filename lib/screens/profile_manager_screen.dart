/// Design Profile Manager (M3): gallery, create / duplicate /
/// rename / delete, preview-before-activate, import / export /
/// share. Follows the M2 design system (editorial header, flat
/// blocks, one raised active profile) and Bengali-first grammar.
///
/// Previews are real components, not mockups: the Remember
/// miniature renders the actual [RememberSection] with clearly
/// labelled sample facts under the candidate profile, the home
/// preview lists that profile's real section order/visibility,
/// and the colour strip uses the profile's actual palette.
/// Switching profiles never touches learning data.
library;

import 'package:flutter/material.dart';

import '../data/story_layout.dart' show FactTile;
import '../design/theme_palettes.dart';
import '../services/design_profile_host.dart';
import '../services/profile_file_channel.dart';
import '../state/app_state.dart';
import '../ui_engine/ui_engine.dart';
import '../widgets/app_theme.dart';
import '../widgets/nirjas_components.dart';
import '../widgets/nirjas_header.dart';
import '../widgets/remember_mosaic.dart';
import 'visual_builder_screen.dart';

class ProfileManagerScreen extends StatefulWidget {
  final AppState state;
  final UiProfileController? controller;
  final ProfileFileChannel fileChannel;

  const ProfileManagerScreen({
    super.key,
    required this.state,
    this.controller,
    this.fileChannel = const ProfileFileChannel(),
  });

  @override
  State<ProfileManagerScreen> createState() => _ProfileManagerScreenState();
}

class _ProfileManagerScreenState extends State<ProfileManagerScreen> {
  UiProfileController get _controller =>
      widget.controller ?? UiProfileController.shared;
  bool get _bn => widget.state.lang == 'bn';
  String _t(String bn, String en) => _bn ? bn : en;

  @override
  void initState() {
    super.initState();
    _controller.ensureLoaded();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _dateLabel(DateTime? stamp) {
    if (stamp == null) return _t('আসল ডিজাইন', 'Original design');
    final local = stamp.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return _t('শেষ বদল: $y-$m-$d', 'Last changed: $y-$m-$d');
  }

  NirjasPalette _paletteFor(UiProfile profile) {
    final id = profile
        .appearance(
            paletteIds: designPaletteIds, fontFamilies: designFontFamilies)
        .paletteId;
    return nirjasPalettes.firstWhere(
      (p) => p.id == id,
      orElse: () => nirjasPalettes.first,
    );
  }

  String _appearanceSummary(UiProfile profile) {
    final a = profile.appearance(
        paletteIds: designPaletteIds, fontFamilies: designFontFamilies);
    final parts = <String>[
      _paletteFor(profile).id,
      if (a.themeMode != null) a.themeMode!,
      if (a.banglaFont != null) a.banglaFont!,
      a.rememberPresentation == 'classic'
          ? _t('কার্ড', 'Cards')
          : _t('মোজাইক', 'Mosaic'),
      if (a.compactDensity == true) _t('কমপ্যাক্ট', 'Compact'),
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Scaffold(
      backgroundColor: AppColors.backgroundFor(brightness),
      appBar: NirjasAppBar(
        title: _t('ডিজাইন প্রোফাইল', 'Design profiles'),
        kicker: _t('আপনার সাজানো রূপ', 'Your saved looks'),
        actions: [
          NirjasIconButton(
            icon: Icons.file_upload_outlined,
            shadow: false,
            tooltip: _t('প্রোফাইল আমদানি', 'Import profile'),
            semanticLabel: _t('প্রোফাইল আমদানি', 'Import profile'),
            onPressed: _controller.loaded ? _import : null,
          ),
          NirjasIconButton(
            icon: Icons.add,
            shadow: false,
            tooltip: _t('নতুন প্রোফাইল', 'New profile'),
            semanticLabel: _t('নতুন প্রোফাইল', 'New profile'),
            onPressed: _controller.loaded ? _create : null,
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (!_controller.loaded) {
            return const Center(child: CircularProgressIndicator());
          }
          final metas = _controller.profileMetas;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.screen),
            children: [
              Text(
                _t(
                  'প্রতিটি প্রোফাইল পুরো অ্যাপের রূপ ধরে রাখে — রঙ, ফন্ট, থিম, হোম লেআউট আর মনে রাখার অংশের সাজ। প্রোফাইল বদলালে বুকমার্ক, ইতিহাস বা পড়ার অগ্রগতি কখনো বদলায় না।',
                  'Each profile keeps the whole look of the app — colours, font, theme, home layout and the Remember design. Switching profiles never changes bookmarks, history or study progress.',
                ),
                style: AppType.bodySmall
                    .copyWith(color: AppColors.textSecondaryFor(brightness)),
              ),
              const SizedBox(height: AppSpacing.s16),
              for (final meta in metas) ...[
                _profileCard(context, meta),
                const SizedBox(height: AppSpacing.s16),
              ],
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                children: [
                  NirjasChip(
                    label: _t('নতুন প্রোফাইল', 'New profile'),
                    selected: false,
                    onSelected: (_) => _create(),
                  ),
                  NirjasChip(
                    label: _t('ফাইল থেকে আমদানি', 'Import from file'),
                    selected: false,
                    onSelected: (_) => _import(),
                  ),
                  // P3: edit the active profile's structure in the
                  // Visual Builder (same session/apply rules).
                  NirjasChip(
                    label: _t('ভিজ্যুয়াল বিল্ডার', 'Visual Builder'),
                    selected: false,
                    onSelected: (_) => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => VisualBuilderScreen(
                          state: widget.state,
                          controller: _controller,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s24),
            ],
          );
        },
      ),
    );
  }

  Widget _profileCard(BuildContext context, DesignProfileMeta meta) {
    final brightness = Theme.of(context).brightness;
    final profile = _controller.profileById(meta.id)!;
    final active = _controller.activeId == meta.id;
    final palette = _paletteFor(profile);
    return NirjasBlock(
      elevation: active ? NirjasElevation.raised : NirjasElevation.flat,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Real palette strip for this profile.
          Row(
            children: [
              for (final color in [
                palette.ground,
                palette.accent,
                palette.sand,
                palette.primaryDark,
                palette.surface,
              ])
                Expanded(
                  child: Container(
                    height: AppSpacing.s12,
                    decoration: BoxDecoration(
                      color: color,
                      border: Border.all(
                          color: AppColors.borderFor(brightness), width: 1),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.s12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  meta.isDefault
                      ? _t('নির্যাস আসল', 'Nirjas Original')
                      : meta.name,
                  style: AppType.title
                      .copyWith(color: AppColors.textPrimaryFor(brightness)),
                ),
              ),
              if (active)
                NirjasTag(label: _t('চলছে', 'Active'), fill: NirjasFill.sand),
              if (meta.isDefault)
                NirjasTag(
                    label: _t('স্থায়ী', 'Permanent'),
                    fill: NirjasFill.surface),
            ],
          ),
          if (meta.description.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s4),
            Text(meta.description,
                style: AppType.bodySmall
                    .copyWith(color: AppColors.textSecondaryFor(brightness))),
          ],
          const SizedBox(height: AppSpacing.s4),
          Text(
            '${_appearanceSummary(profile)} · ${_dateLabel(meta.modifiedAt)}',
            style: AppType.meta
                .copyWith(color: AppColors.textMutedFor(brightness)),
          ),
          const SizedBox(height: AppSpacing.s12),
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              if (!active)
                NirjasChip(
                  label: _t('ব্যবহার করুন', 'Use this'),
                  selected: false,
                  onSelected: (_) {
                    _controller.activateProfile(meta.id);
                    _snack(_t('প্রোফাইল চালু হয়েছে', 'Profile applied'));
                  },
                ),
              NirjasChip(
                label: _t('আগে দেখুন', 'Preview'),
                selected: false,
                onSelected: (_) => _preview(profile),
              ),
              NirjasChip(
                label: _t('অনুলিপি', 'Duplicate'),
                selected: false,
                onSelected: (_) {
                  final copy = _controller.duplicateProfile(meta.id);
                  if (copy != null) {
                    _snack(_t('অনুলিপি তৈরি হয়েছে', 'Copy created'));
                  }
                },
              ),
              if (!meta.isDefault)
                NirjasChip(
                  label: _t('নাম বদলান', 'Rename'),
                  selected: false,
                  onSelected: (_) => _rename(meta),
                ),
              NirjasChip(
                label: _t('শেয়ার', 'Share'),
                selected: false,
                onSelected: (_) => _share(profile),
              ),
              NirjasChip(
                label: _t('ফাইলে রাখুন', 'Save to file'),
                selected: false,
                onSelected: (_) => _save(profile),
              ),
              if (!meta.isDefault)
                NirjasChip(
                  label: _t('মুছুন', 'Delete'),
                  selected: false,
                  onSelected: (_) => _delete(meta),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Preview ---------------------------------------------------

  void _preview(UiProfile profile) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _ProfilePreview(
        profile: profile,
        palette: _paletteFor(profile),
        bn: _bn,
        active: _controller.activeId == profile.profileId,
        onActivate: () {
          _controller.activateProfile(profile.profileId);
          Navigator.of(sheetContext).pop();
          _snack(_t('প্রোফাইল চালু হয়েছে', 'Profile applied'));
        },
      ),
    );
  }

  // --- Create / rename / delete ----------------------------------

  Future<void> _create() async {
    final nameController = TextEditingController();
    var source = 'blank'; // blank | current | <profileId>
    final metas = _controller.profileMetas;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(_t('নতুন ডিজাইন প্রোফাইল', 'New design profile')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  maxLength: 80,
                  decoration: InputDecoration(
                    labelText: _t('নাম', 'Name'),
                    hintText: _t('যেমন: পড়ার টেবিল', 'e.g. Study desk'),
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
                Text(_t('কোথা থেকে শুরু করবেন?', 'Start from'),
                    style: AppType.label),
                const SizedBox(height: AppSpacing.s8),
                Wrap(
                  spacing: AppSpacing.s8,
                  runSpacing: AppSpacing.s8,
                  children: [
                    NirjasChip(
                      label: _t('আসল ডিজাইন', 'Original design'),
                      selected: source == 'blank',
                      onSelected: (_) => setDialogState(() => source = 'blank'),
                    ),
                    NirjasChip(
                      label: _t('এখনকার অনুলিপি', 'Copy current'),
                      selected: source == 'current',
                      onSelected: (_) =>
                          setDialogState(() => source = 'current'),
                    ),
                    for (final meta in metas.where((m) => !m.isDefault))
                      NirjasChip(
                        label: _t(
                            '${meta.name}-এর অনুলিপি', 'Copy of ${meta.name}'),
                        selected: source == meta.id,
                        onSelected: (_) =>
                            setDialogState(() => source = meta.id),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(_t('বাতিল', 'Cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(_t('তৈরি করুন', 'Create')),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    final name = nameController.text.trim().isEmpty
        ? _t('আমার ডিজাইন', 'My design')
        : nameController.text.trim();
    final sourceProfile = switch (source) {
      'blank' => null,
      'current' => _controller.profile,
      _ => _controller.profileById(source),
    };
    _controller.createProfile(
        name: name, source: sourceProfile, activate: true);
    _snack(_t('নতুন প্রোফাইল চালু হয়েছে', 'New profile created and applied'));
  }

  Future<void> _rename(DesignProfileMeta meta) async {
    final nameController = TextEditingController(text: meta.name);
    final descController = TextEditingController(text: meta.description);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_t('নাম ও বিবরণ', 'Name and description')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              maxLength: 80,
              decoration: InputDecoration(labelText: _t('নাম', 'Name')),
            ),
            TextField(
              controller: descController,
              maxLength: 280,
              decoration:
                  InputDecoration(labelText: _t('বিবরণ', 'Description')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_t('বাতিল', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_t('রাখুন', 'Save')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = _controller.renameProfile(meta.id, nameController.text,
        description: descController.text);
    _snack(ok
        ? _t('নাম রাখা হয়েছে', 'Profile renamed')
        : _t('নাম খালি রাখা যাবে না', 'Name cannot be empty'));
  }

  Future<void> _delete(DesignProfileMeta meta) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_t('প্রোফাইল মুছবেন?', 'Delete this profile?')),
        content: Text(_t(
          '“${meta.name}” মুছে যাবে। আপনার বুকমার্ক, ইতিহাস আর পড়ার অগ্রগতি অক্ষত থাকবে।',
          '“${meta.name}” will be deleted. Your bookmarks, history and study progress stay untouched.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_t('বাতিল', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_t('মুছুন', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await _controller.deleteProfile(meta.id);
    if (mounted) {
      _snack(ok
          ? _t('প্রোফাইল মোছা হয়েছে', 'Profile deleted')
          : _t('প্রোফাইল মোছা যায়নি', 'Could not delete profile'));
    }
  }

  // --- Export / import --------------------------------------------

  Future<void> _share(UiProfile profile) async {
    final ok = await widget.fileChannel.shareProfileFile(
      designProfileFileName(profile),
      exportDesignProfile(profile),
    );
    if (!ok && mounted) {
      _snack(_t('শেয়ার করা যায়নি', 'Sharing is not available here'));
    }
  }

  Future<void> _save(UiProfile profile) async {
    final ok = await widget.fileChannel.saveProfileFile(
      designProfileFileName(profile),
      exportDesignProfile(profile),
    );
    if (mounted) {
      _snack(ok
          ? _t('ফাইল রাখা হয়েছে', 'Profile file saved')
          : _t('ফাইল রাখা হয়নি', 'Save cancelled'));
    }
  }

  Future<void> _import() async {
    final text = await widget.fileChannel.pickProfileFile();
    if (text == null || !mounted) return;
    final result = importDesignProfile(
      text,
      paletteIds: designPaletteIds,
      fontFamilies: designFontFamilies,
    );
    if (!result.ok) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(_t('আমদানি করা যায়নি', 'Could not import')),
          content: Text(_bn ? result.errorBn! : result.errorEn!),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(_t('ঠিক আছে', 'OK')),
            ),
          ],
        ),
      );
      return;
    }
    final imported = result.profile!;
    if (!mounted) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _ProfilePreview(
        profile: imported,
        palette: _paletteFor(imported),
        bn: _bn,
        active: false,
        dropped: result.dropped,
        importMode: true,
        onActivate: () => Navigator.of(sheetContext).pop('use'),
        onImportOnly: () => Navigator.of(sheetContext).pop('import'),
      ),
    );
    if (choice == null || !mounted) return;
    _controller.addImportedProfile(imported, activate: choice == 'use');
    _snack(_t('প্রোফাইল আমদানি হয়েছে', 'Profile imported'));
  }
}

/// Preview sheet: real Remember miniature (labelled sample
/// facts) + real home section order under the candidate
/// profile, then explicit activation / import confirmation.
class _ProfilePreview extends StatelessWidget {
  final UiProfile profile;
  final NirjasPalette palette;
  final bool bn;
  final bool active;
  final List<String> dropped;
  final bool importMode;
  final VoidCallback onActivate;
  final VoidCallback? onImportOnly;

  const _ProfilePreview({
    required this.profile,
    required this.palette,
    required this.bn,
    required this.active,
    required this.onActivate,
    this.dropped = const [],
    this.importMode = false,
    this.onImportOnly,
  });

  String _t(String bnText, String enText) => bn ? bnText : enText;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final previewController = UiProfileController(
      store: MemoryUiProfileStore(),
      defaultProfile: profile,
    );
    final homeChildren =
        profile.screen('home')?.root.children ?? const <UiNode>[];
    final labels = {
      for (final m in homeSectionMeta) m.nodeId: bn ? m.labelBn : m.labelEn,
    };
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              profile.isDefaultProfile
                  ? _t('নির্যাস আসল', 'Nirjas Original')
                  : profile.name,
              style: AppType.title
                  .copyWith(color: AppColors.textPrimaryFor(brightness)),
            ),
            if (profile.description.isNotEmpty)
              Text(profile.description,
                  style: AppType.bodySmall
                      .copyWith(color: AppColors.textSecondaryFor(brightness))),
            const SizedBox(height: AppSpacing.s12),
            Text(
                _t('মনে রাখুন — নমুনা তথ্য দিয়ে আসল রূপ',
                    'Remember — real design, sample facts'),
                style: AppType.label
                    .copyWith(color: AppColors.textPrimaryFor(brightness))),
            const SizedBox(height: AppSpacing.s8),
            Container(
              color: palette.ground,
              padding: const EdgeInsets.all(AppSpacing.s12),
              child: IgnorePointer(
                child: RememberSection(
                  tiles: [
                    FactTile(
                      label: _t('নমুনা: অংশ কত?', 'Sample: share?'),
                      value: '42%',
                      displayValue: '42%',
                      isNumeric: true,
                      original: _t('নমুনা বাক্য: মোটের ৪২% এই খাতে গেছে।',
                          'Sample sentence: 42% of the total went to this sector.'),
                    ),
                    FactTile(
                      label: _t('নমুনা: বৃদ্ধি কত?', 'Sample: growth?'),
                      value: '8%',
                      displayValue: '8%',
                      isNumeric: true,
                      original: _t('নমুনা বাক্য: গত বছরের তুলনায় ৮% বেড়েছে।',
                          'Sample sentence: it grew 8% year on year.'),
                    ),
                  ],
                  lang: bn ? 'bn' : 'en',
                  showChrome: false,
                  initiallyRevealed: true,
                  uiController: previewController,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            Text(_t('হোম স্ক্রিনের সাজ', 'Home layout'),
                style: AppType.label
                    .copyWith(color: AppColors.textPrimaryFor(brightness))),
            const SizedBox(height: AppSpacing.s8),
            for (final node in homeChildren)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.s4),
                child: Row(
                  children: [
                    Icon(
                      node.visible
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: AppIconSizes.small,
                      color: AppColors.textMutedFor(brightness),
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Expanded(
                      child: Text(
                        labels[node.id] ?? node.id,
                        style: AppType.bodySmall.copyWith(
                          color: node.visible
                              ? AppColors.textPrimaryFor(brightness)
                              : AppColors.textMutedFor(brightness),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (dropped.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s16),
              Text(
                _t('এই ফাইলের কিছু অংশ এই সংস্করণে চলবে না, বাদ যাবে:',
                    'Parts of this file are not supported here and will be dropped:'),
                style: AppType.bodySmall
                    .copyWith(color: AppColors.textSecondaryFor(brightness)),
              ),
              for (final item in dropped.take(8))
                Text('• $item',
                    style: AppType.meta
                        .copyWith(color: AppColors.textMutedFor(brightness))),
            ],
            const SizedBox(height: AppSpacing.s16),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                if (!active)
                  NirjasButton(
                    label: importMode
                        ? _t('আমদানি করে ব্যবহার করুন', 'Import and use')
                        : _t('এই প্রোফাইল ব্যবহার করুন', 'Use this profile'),
                    onPressed: onActivate,
                  ),
                if (importMode && onImportOnly != null)
                  NirjasButton(
                    label: _t('শুধু আমদানি করুন', 'Import only'),
                    variant: NirjasButtonVariant.secondary,
                    onPressed: onImportOnly,
                  ),
                NirjasButton(
                  label: _t('বাতিল', 'Cancel'),
                  variant: NirjasButtonVariant.secondary,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
