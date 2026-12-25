import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../audio/sound_service.dart';
import '../../data/storage_service.dart';
import '../../engine/engine_models.dart';
import '../../engine/stockfish_service.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_theme.dart';
import '../../theme/board_themes.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _showLicense(BuildContext context) async {
    String text = '';
    try {
      text = await rootBundle.loadString('assets/licenses/STOCKFISH_GPL3.txt');
    } catch (_) {
      text = 'Stockfish 19 — GNU General Public License v3.0\nhttps://github.com/official-stockfish/Stockfish';
    }
    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Stockfish 19 (GPL-3.0)'),
        content: SizedBox(
          width: double.maxFinite,
          height: 340,
          child: SingleChildScrollView(
            child: Text(text, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storage = StorageService.instance;
    final sf = StockfishService.instance;

    return ValueListenableBuilder<AppSettings>(
      valueListenable: storage.settings,
      builder: (_, settings, _) {
        final s = AppStrings(settings.langCode);
        final hr = settings.isCroatian;

        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Text(s.navSettings,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),

              // 1. Live Stockfish 19 Diagnostics Card
              Text(s.engineSection,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.accentBright)),
              const SizedBox(height: 6),
              ValueListenableBuilder<EngineStatus>(
                valueListenable: sf.status,
                builder: (_, st, _) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                st.usingFallback ? Icons.info_outline : Icons.verified_rounded,
                                color: st.usingFallback ? AppColors.warning : AppColors.accentBright,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  st.engineName,
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (st.running ? AppColors.accent : AppColors.warning)
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  st.usingFallback
                                      ? 'FALLBACK'
                                      : (st.running ? 'ACTIVE' : 'STANDBY'),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: st.running ? AppColors.accentBright : AppColors.warning,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'SFNNv16 NNUE · ABI: ${st.primaryAbi} · Cores: ${st.cpuCores}'
                            '${st.androidVersion.isNotEmpty ? ' · Android ${st.androidVersion}' : ''}'
                            '${st.deviceModel.isNotEmpty ? '\n${st.deviceModel}' : ''}'
                            '${st.lastError != null && st.lastError!.isNotEmpty ? '\n⚠ ${st.lastError}' : ''}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: st.lastError != null && st.lastError!.isNotEmpty
                                  ? AppColors.warning
                                  : AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final ok = await sf.restart();
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(ok
                                            ? (hr ? 'Stockfish 19 je aktivan!' : 'Stockfish 19 is active!')
                                            : (hr ? 'Nije uspjelo — otvori Log za detalje.' : 'Failed — open Log for details.')),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.refresh_rounded, size: 16),
                                  label: Text(hr ? 'Pokreni SF19' : 'Restart SF19', style: const TextStyle(fontSize: 12)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final diag = await sf.fetchDiagnostics();
                                  if (!context.mounted) return;
                                  final logs = (diag['recentLog'] as List<dynamic>? ?? []).join('\n');
                                  showDialog<void>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      backgroundColor: AppColors.surface,
                                      title: const Text('Stockfish 19 Log'),
                                      content: SizedBox(
                                        width: double.maxFinite,
                                        height: 300,
                                        child: SingleChildScrollView(
                                          child: Text(
                                            'Path: ${diag['binaryPath']}\nSize: ${diag['sizeBytes']} B\nError: ${diag['lastError']}\n\n$logs',
                                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                          ),
                                        ),
                                      ),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
                                      ],
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.bug_report_outlined, size: 16),
                                label: const Text('Log', style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                          const Divider(height: 18),
                          Row(
                            children: [
                              Expanded(child: Text('${s.threads}: ${settings.sfThreads}')),
                              SegmentedButton<int>(
                                showSelectedIcon: false,
                                segments: const [
                                  ButtonSegment(value: 1, label: Text('1')),
                                  ButtonSegment(value: 2, label: Text('2')),
                                  ButtonSegment(value: 3, label: Text('3')),
                                  ButtonSegment(value: 4, label: Text('4')),
                                ],
                                selected: {settings.sfThreads},
                                onSelectionChanged: (v) async {
                                  await storage.updateSettings(settings.copyWith(sfThreads: v.first));
                                  await sf.configure(threads: v.first);
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(child: Text('${s.hashSize}: ${settings.sfHashMb}')),
                              SegmentedButton<int>(
                                showSelectedIcon: false,
                                segments: const [
                                  ButtonSegment(value: 16, label: Text('16')),
                                  ButtonSegment(value: 32, label: Text('32')),
                                  ButtonSegment(value: 64, label: Text('64')),
                                  ButtonSegment(value: 128, label: Text('128')),
                                ],
                                selected: {settings.sfHashMb},
                                onSelectionChanged: (v) async {
                                  await storage.updateSettings(settings.copyWith(sfHashMb: v.first));
                                  await sf.configure(hashMb: v.first);
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // 2. Appearance & Board Themes
              Text(s.appearanceSection,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.accentBright)),
              const SizedBox(height: 6),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.boardTheme, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: BoardThemeConfig.all.map((t) {
                          final sel = settings.boardThemeId == t.id;
                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => storage.updateSettings(settings.copyWith(boardThemeId: t.id)),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                color: sel ? AppColors.accent.withValues(alpha: 0.2) : AppColors.surfaceHigh,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: sel ? AppColors.accentBright : AppColors.border,
                                  width: sel ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(3),
                                    child: SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: Column(
                                        children: [
                                          Expanded(
                                            child: Row(children: [
                                              Expanded(child: Container(color: t.light)),
                                              Expanded(child: Container(color: t.dark)),
                                            ]),
                                          ),
                                          Expanded(
                                            child: Row(children: [
                                              Expanded(child: Container(color: t.dark)),
                                              Expanded(child: Container(color: t.light)),
                                            ]),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Text(t.label(hr), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const Divider(height: 20),
                      Text(s.pieceStyle, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      SegmentedButton<String>(
                        segments: [
                          ButtonSegment(value: 'cburnett', label: Text(PieceStyle.cburnett.label(hr))),
                          ButtonSegment(value: 'merida', label: Text(PieceStyle.merida.label(hr))),
                        ],
                        selected: {settings.pieceStyleId},
                        onSelectionChanged: (v) =>
                            storage.updateSettings(settings.copyWith(pieceStyleId: v.first)),
                      ),
                      const Divider(height: 20),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.showCoords),
                        value: settings.showCoords,
                        onChanged: (v) => storage.updateSettings(settings.copyWith(showCoords: v)),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.showLegal),
                        value: settings.showLegalMoves,
                        onChanged: (v) => storage.updateSettings(settings.copyWith(showLegalMoves: v)),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.showArrows),
                        value: settings.showArrows,
                        onChanged: (v) => storage.updateSettings(settings.copyWith(showArrows: v)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 3. Gameplay, Coach, Audio & Language
              Text(s.gameplaySection,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.accentBright)),
              const SizedBox(height: 6),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.liveCoach),
                        value: settings.liveCoach,
                        onChanged: (v) => storage.updateSettings(settings.copyWith(liveCoach: v)),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.showMultiPv),
                        value: settings.showMultiPv,
                        onChanged: (v) => storage.updateSettings(settings.copyWith(showMultiPv: v)),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.soundEffects),
                        value: settings.soundEnabled,
                        onChanged: (v) => storage.updateSettings(settings.copyWith(soundEnabled: v)),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.haptics),
                        value: settings.hapticsEnabled,
                        onChanged: (v) => storage.updateSettings(settings.copyWith(hapticsEnabled: v)),
                      ),
                      const Divider(height: 12),
                      Row(
                        children: [
                          Expanded(child: Text(s.language)),
                          OutlinedButton.icon(
                            onPressed: () {
                              showDialog<void>(
                                context: context,
                                builder: (ctx) => SimpleDialog(
                                  backgroundColor: AppColors.surface,
                                  title: Text(s.language),
                                  children: kSupportedLanguages.map((lang) {
                                    final selected = settings.langCode == lang.code;
                                    return SimpleDialogOption(
                                      onPressed: () {
                                        storage.updateSettings(
                                          settings.copyWith(langCode: lang.code),
                                        );
                                        Navigator.pop(ctx);
                                      },
                                      child: Row(
                                        children: [
                                          Icon(
                                            selected
                                                ? Icons.check_circle_rounded
                                                : Icons.circle_outlined,
                                            size: 18,
                                            color: selected
                                                ? AppColors.accentBright
                                                : AppColors.textSecondary,
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            lang.label,
                                            style: TextStyle(
                                              fontWeight: selected
                                                  ? FontWeight.w800
                                                  : FontWeight.w500,
                                              color: selected
                                                  ? AppColors.accentBright
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              );
                            },
                            icon: const Icon(Icons.language_rounded, size: 17),
                            label: Text(
                              kSupportedLanguages
                                  .firstWhere(
                                    (l) => l.code == settings.langCode,
                                    orElse: () => kSupportedLanguages.first,
                                  )
                                  .label,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 3b. Accessibility (Blind & Low Vision)
              Text(s.accessibilitySection,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.gold)),
              const SizedBox(height: 6),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.accessibilitySection),
                        subtitle: Text(hr
                            ? 'Uključuje glasovni najavljivač poteza (TTS) i visoki kontrast.'
                            : 'Enables spoken move announcements (TTS) & high contrast.'),
                        value: settings.accessibilityMode,
                        onChanged: (v) => storage.updateSettings(settings.copyWith(
                          accessibilityMode: v,
                          ttsEnabled: v ? true : settings.ttsEnabled,
                          boardThemeId: v ? 'high_contrast' : settings.boardThemeId,
                          showCoords: v ? true : settings.showCoords,
                        )),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.ttsLabel),
                        value: settings.ttsEnabled,
                        onChanged: (v) => storage.updateSettings(settings.copyWith(ttsEnabled: v)),
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            final msg = hr
                                ? 'Glasovni šahovski pomoćnik je uključen. Bijeli skakač f3!'
                                : 'Chess voice assistant is ready. White knight f3!';
                            SoundService.instance.speak(msg, force: true);
                          },
                          icon: const Icon(Icons.volume_up_rounded, size: 18),
                          label: Text(hr ? 'Test glasa (TTS)' : 'Test Voice (TTS)'),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 4. About & GPL-3.0 Attribution
              Text(s.aboutSection,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.accentBright)),
              const SizedBox(height: 6),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          'assets/images/chess_trainer_emblem.jpg',
                          width: 34,
                          height: 34,
                          fit: BoxFit.cover,
                        ),
                      ),
                      title: const Text('Chess trAIner · v1.4.0'),
                      subtitle: Text(hr
                          ? '100% besplatno · Bez oglasa · Bez računa · Offline prvo'
                          : '100% free · No ads · No account · Offline first'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.gavel_rounded, color: AppColors.gold),
                      title: const Text('Stockfish 19 (GPL-3.0)'),
                      subtitle: Text(hr
                          ? 'Službeni Stockfish 19 univerzalni ARM64 motor (SFNNv16 NNUE).'
                          : 'Official Stockfish 19 universal ARM64 engine (SFNNv16 NNUE).'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _showLicense(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }
}
