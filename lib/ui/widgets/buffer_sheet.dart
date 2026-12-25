import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../data/storage_service.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_theme.dart';

/// Opens the persistent in-app PGN/FEN Buffer (internal clipboard) sheet.
/// Everything saved here lives inside Chess M2 without leaving the app.
Future<void> showBufferSheet({
  required BuildContext context,
  required AppStrings s,
  required void Function(BufferEntry entry) onLoadEntry,
  void Function(String fen)? onPlayFen,
  Future<void> Function()? onSaveCurrentFen,
  Future<void> Function()? onSaveCurrentPgn,
  String? initialFilter, // 'all', 'fen', 'pgn'
}) {
  final storage = StorageService.instance;
  String filter = initialFilter ?? 'all';

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final hr = s.hr;
        return ValueListenableBuilder<List<BufferEntry>>(
          valueListenable: storage.buffer,
          builder: (_, all, _) {
            final shown = filter == 'all'
                ? all
                : all.where((e) => e.type == filter).toList();
            final fenCount = all.where((e) => e.isFen).length;
            final pgnCount = all.where((e) => e.isPgn).length;

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.72,
              minChildSize: 0.45,
              maxChildSize: 0.92,
              builder: (_, scrollCtrl) => SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
                      child: Row(
                        children: [
                          const Icon(Icons.inventory_2_rounded,
                              color: AppColors.accentBright, size: 21),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${s.bufferTitle} (${all.length})',
                              style: const TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (all.isNotEmpty)
                            IconButton(
                              tooltip: hr ? 'Isprazni Buffer' : 'Clear Buffer',
                              icon: const Icon(Icons.delete_sweep_rounded,
                                  color: AppColors.danger, size: 21),
                              onPressed: () async {
                                final ok = await showDialog<bool>(
                                  context: ctx,
                                  builder: (dCtx) => AlertDialog(
                                    backgroundColor: AppColors.surface,
                                    title: Text(hr ? 'Isprazniti Buffer?' : 'Clear Buffer?'),
                                    content: Text(
                                      hr
                                          ? 'Obrisati sve spremljene FEN i PGN unose (${all.length})?'
                                          : 'Delete all saved FEN and PGN entries (${all.length})?',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(dCtx, false),
                                        child: Text(s.cancel),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.danger,
                                        ),
                                        onPressed: () => Navigator.pop(dCtx, true),
                                        child: Text(s.delete,
                                            style: const TextStyle(color: Colors.white)),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok == true) {
                                  await storage.clearBuffer();
                                }
                              },
                            ),
                        ],
                      ),
                    ),
                    if (onSaveCurrentFen != null || onSaveCurrentPgn != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
                        child: Row(
                          children: [
                            if (onSaveCurrentFen != null)
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: () async {
                                    await onSaveCurrentFen();
                                    if (ctx.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(s.savedToBuffer),
                                          duration: const Duration(seconds: 2),
                                        ),
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.bookmark_add_outlined,
                                      size: 16, color: AppColors.teal),
                                  label: Text(
                                    hr ? '+ Trenutni FEN' : '+ Current FEN',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                              ),
                            if (onSaveCurrentFen != null && onSaveCurrentPgn != null)
                              const SizedBox(width: 8),
                            if (onSaveCurrentPgn != null)
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: () async {
                                    await onSaveCurrentPgn();
                                    if (ctx.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(s.savedToBuffer),
                                          duration: const Duration(seconds: 2),
                                        ),
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.bookmark_add_outlined,
                                      size: 16, color: AppColors.gold),
                                  label: Text(
                                    hr ? '+ Trenutni PGN' : '+ Current PGN',
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Wrap(
                        spacing: 6,
                        children: [
                          ChoiceChip(
                            label: Text('${hr ? "Sve" : "All"} (${all.length})',
                                style: const TextStyle(fontSize: 11.5)),
                            selected: filter == 'all',
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) => setSheet(() => filter = 'all'),
                          ),
                          ChoiceChip(
                            label: Text('FEN ($fenCount)',
                                style: const TextStyle(fontSize: 11.5)),
                            selected: filter == 'fen',
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) => setSheet(() => filter = 'fen'),
                          ),
                          ChoiceChip(
                            label: Text('PGN ($pgnCount)',
                                style: const TextStyle(fontSize: 11.5)),
                            selected: filter == 'pgn',
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) => setSheet(() => filter = 'pgn'),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 12),
                    Expanded(
                      child: shown.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  s.bufferEmpty,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                            )
                          : ListView.builder(
                              controller: scrollCtrl,
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                              itemCount: shown.length,
                              itemBuilder: (_, idx) {
                                final e = shown[idx];
                                final isLatest = all.isNotEmpty && all.first.id == e.id;
                                final badgeColor = e.isFen ? AppColors.teal : AppColors.gold;
                                final dt = e.createdAt;
                                final stamp =
                                    '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}. '
                                    '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                                final preview = e.content.replaceAll(RegExp(r'\s+'), ' ');

                                return Card(
                                  margin: const EdgeInsets.only(bottom: 7),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: BorderSide(
                                      color: isLatest
                                          ? badgeColor.withValues(alpha: 0.65)
                                          : AppColors.border,
                                    ),
                                  ),
                                  child: ListTile(
                                    contentPadding:
                                        const EdgeInsets.fromLTRB(12, 4, 4, 4),
                                    leading: Container(
                                      width: 44,
                                      padding: const EdgeInsets.symmetric(vertical: 6),
                                      decoration: BoxDecoration(
                                        color: badgeColor.withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Center(
                                        child: Text(
                                          e.type.toUpperCase(),
                                          style: TextStyle(
                                            color: badgeColor,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ),
                                    title: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            e.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                        if (isLatest)
                                          Container(
                                            margin: const EdgeInsets.only(left: 4),
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 5, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: badgeColor.withValues(alpha: 0.2),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              hr ? 'Zadnje' : 'Latest',
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                                color: badgeColor,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const SizedBox(height: 2),
                                        Text(
                                          preview,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textSecondary,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                        Text(
                                          stamp,
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: AppColors.textSecondary
                                                .withValues(alpha: 0.75),
                                          ),
                                        ),
                                      ],
                                    ),
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      onLoadEntry(e);
                                    },
                                    trailing: PopupMenuButton<String>(
                                      onSelected: (action) async {
                                        if (action == 'load') {
                                          Navigator.pop(ctx);
                                          onLoadEntry(e);
                                        } else if (action == 'play' &&
                                            onPlayFen != null) {
                                          Navigator.pop(ctx);
                                          onPlayFen(e.content);
                                        } else if (action == 'view') {
                                          showDialog<void>(
                                            context: ctx,
                                            builder: (vCtx) => AlertDialog(
                                              backgroundColor: AppColors.surface,
                                              title: Text(
                                                  '${e.type.toUpperCase()} · ${e.label}'),
                                              content: SingleChildScrollView(
                                                child: SelectableText(
                                                  e.content,
                                                  style: const TextStyle(
                                                    fontFamily: 'monospace',
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () => Navigator.pop(vCtx),
                                                  child: Text(s.close),
                                                ),
                                              ],
                                            ),
                                          );
                                        } else if (action == 'copy_os') {
                                          await Clipboard.setData(
                                              ClipboardData(text: e.content));
                                          if (ctx.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text(s.copied)),
                                            );
                                          }
                                        } else if (action == 'delete') {
                                          await storage.deleteBufferEntry(e.id);
                                        }
                                      },
                                      itemBuilder: (_) => [
                                        PopupMenuItem(
                                          value: 'load',
                                          child: Text(s.loadPosition),
                                        ),
                                        if (e.isFen && onPlayFen != null)
                                          PopupMenuItem(
                                            value: 'play',
                                            child: Text(s.playFromHere),
                                          ),
                                        PopupMenuItem(
                                          value: 'view',
                                          child: Text(hr ? 'Prikaži tekst' : 'View text'),
                                        ),
                                        PopupMenuItem(
                                          value: 'copy_os',
                                          child: Text(hr
                                              ? 'Kopiraj van aplikacije'
                                              : 'Copy to OS clipboard'),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Text(
                                            s.delete,
                                            style:
                                                const TextStyle(color: AppColors.danger),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ),
  );
}
