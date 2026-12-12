import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:khudkibook/screens/legal/legal_documents.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/ui.dart';

class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, this.document});

  final LegalDocId? document;

  @override
  Widget build(BuildContext context) {
    final LegalDocId? id = document;
    if (id == null) return const _LegalHub();
    return _LegalDocumentView(document: legalDocumentFor(id));
  }
}

Future<void> openLegalLink(BuildContext context, String url) async {
  final Uri? uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return;
  try {
    final bool launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      showAppSnack(
        context,
        'Could not open that link',
        icon: Icons.open_in_new_rounded,
        accent: AppColors.warning,
      );
    }
  } catch (_) {
    if (context.mounted) {
      showAppSnack(
        context,
        'Could not open that link',
        icon: Icons.open_in_new_rounded,
        accent: AppColors.warning,
      );
    }
  }
}

void openLegalDocument(BuildContext context, LegalDocId id) {
  Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => LegalScreen(document: id)),
  );
}

class LegalConsentLine extends StatelessWidget {
  const LegalConsentLine({
    super.key,
    this.prefix = 'By continuing, you agree to our ',
  });

  final String prefix;

  @override
  Widget build(BuildContext context) {
    final TextStyle style =
        context.tt.bodySmall!.copyWith(color: context.muted);
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(prefix, style: style),
        _consentLink(context, 'Terms', LegalDocId.terms),
        Text(' & ', style: style),
        _consentLink(context, 'Privacy Policy', LegalDocId.privacy),
        Text('.', style: style),
      ],
    );
  }

  Widget _consentLink(BuildContext context, String label, LegalDocId id) {
    return TextButton(
      onPressed: () => openLegalDocument(context, id),
      style: TextButton.styleFrom(
        minimumSize: Size.zero,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(label),
    );
  }
}

class _LegalHub extends StatelessWidget {
  const _LegalHub();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(title: const Text('Legal & policies')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: <Widget>[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('The fine print, made simple', style: context.tt.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Everything that governs your use of Khudkibook — from your '
                  'privacy to how we handle copyrighted material. These '
                  'documents are available in the app even when you are offline.',
                  style: context.tt.bodySmall!.copyWith(color: context.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const SectionHeader(
            title: 'Documents',
            subtitle: 'Tap to read the full policy',
          ),
          for (final LegalDocument document in legalDocuments) ...<Widget>[
            AppCard(
              padding: EdgeInsets.zero,
              onTap: () => openLegalDocument(context, document.id),
              child: ListTile(
                leading: GradientIconTile(
                  icon: document.icon,
                  color: AppColors.brand,
                ),
                title: Text(document.title, style: context.tt.titleSmall),
                subtitle: Text(
                  document.subtitle,
                  style: context.tt.bodySmall!.copyWith(color: context.muted),
                ),
                trailing: const AppIcon(
                  Icons.chevron_right_rounded,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          const SizedBox(height: AppSpacing.md),
          const SectionHeader(title: 'Questions?'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: AppIcon(Icons.mail_outline_rounded,
                      color: context.muted),
                  title: Text('Email the team', style: context.tt.titleSmall),
                  subtitle: const Text('support@khudkibook.in'),
                  trailing: const AppIcon(Icons.open_in_new_rounded, size: 20),
                  onTap: () => openLegalLink(
                    context,
                    'mailto:support@khudkibook.in',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: AppIcon(Icons.language_rounded, color: context.muted),
                  title: Text('Visit khudkibook.in', style: context.tt.titleSmall),
                  subtitle: const Text('Read the policies on the website'),
                  trailing: const AppIcon(Icons.open_in_new_rounded, size: 20),
                  onTap: () => openLegalLink(context, 'https://khudkibook.in'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegalDocumentView extends StatelessWidget {
  const _LegalDocumentView({required this.document});

  final LegalDocument document;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(
        title: Text(document.title),
        actions: <Widget>[
          IconButton(
            tooltip: 'Open on website',
            icon: const AppIcon(Icons.open_in_new_rounded),
            onPressed: () => openLegalLink(context, document.url),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: <Widget>[
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                GradientIconTile(
                  icon: document.icon,
                  color: AppColors.brand,
                  size: 48,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(document.title, style: context.tt.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        document.subtitle,
                        style: context.tt.bodySmall!
                            .copyWith(color: context.muted),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        document.updated,
                        style: context.tt.labelSmall!
                            .copyWith(color: AppColors.brand),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (final LegalSection section in document.sections) ...<Widget>[
            SectionHeader(title: section.title),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final String paragraph in section.paragraphs) ...<Widget>[
                    Text(paragraph, style: context.tt.bodyMedium),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  for (int i = 0; i < section.bullets.length; i++) ...<Widget>[
                    _Bullet(
                      label: section.ordered ? '${i + 1}.' : '•',
                      text: section.bullets[i],
                    ),
                    if (i != section.bullets.length - 1)
                      const SizedBox(height: AppSpacing.sm),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (document.links.isNotEmpty) ...<Widget>[
            const SectionHeader(
              title: 'Related links',
              subtitle: 'Opens in your browser or mail app',
            ),
            AppCard(
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  for (final LegalLink link in document.links)
                    OutlinedButton.icon(
                      onPressed: () => openLegalLink(context, link.url),
                      icon: const AppIcon(Icons.open_in_new_rounded, size: 16),
                      label: Text(link.label),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          const SectionHeader(title: 'More from Khudkibook'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              for (final LegalDocument other
                  in legalDocuments.where((LegalDocument item) =>
                      item.id != document.id))
                ActionChip(
                  label: Text(other.title),
                  onPressed: () => openLegalDocument(context, other.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.label, required this.text});

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: AppSpacing.lg,
          child: Text(label, style: context.tt.bodyMedium),
        ),
        Expanded(child: Text(text, style: context.tt.bodyMedium)),
      ],
    );
  }
}
