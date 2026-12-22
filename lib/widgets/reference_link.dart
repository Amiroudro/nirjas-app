import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// A missing or malformed citation remains plain text.
class ReferenceLink extends StatelessWidget {
  final String label;
  final String? url;
  const ReferenceLink(this.label, this.url, {super.key});
  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(url ?? '');
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return Text(label);
    }
    return TextButton.icon(
      icon: const Icon(Icons.open_in_new, size: 16),
      label: Text(label),
      onPressed: () async {
        try {
          if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
            return;
          }
        } catch (_) {/* Let the reader copy the URL. */}
        if (!context.mounted) return;
        showDialog<void>(
            context: context,
            builder: (_) => AlertDialog(
                title: Text(label), content: SelectableText(uri.toString())));
      },
    );
  }
}
