import 'package:material_ui/material_ui.dart';
import '../../audio/sound_service.dart';
import '../../data/famous_games_loader.dart';
import '../../data/modern_players_service.dart';
import '../../data/storage_service.dart';
import '../../l10n/app_strings.dart';
import '../../theme/app_theme.dart';

class OnlinePlayScreen extends StatefulWidget {
  final void Function(FamousGameEntry game) onAnalyzeGame;

  const OnlinePlayScreen({super.key, required this.onAnalyzeGame});

  @override
  State<OnlinePlayScreen> createState() => _OnlinePlayScreenState();
}

class _OnlinePlayScreenState extends State<OnlinePlayScreen> {
  final _svc = ModernPlayersService.instance;
  List<Map<String, dynamic>> _tvChannels = [];
  List<Map<String, dynamic>> _broadcasts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadLive();
  }

  Future<void> _loadLive() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      _svc.fetchLichessTvChannels(),
      _svc.fetchLichessBroadcasts(),
    ]);
    if (!mounted) return;
    setState(() {
      _tvChannels = results[0];
      _broadcasts = results[1];
      _loading = false;
    });
  }

  static const _servers = [
    (
      name: 'Lichess.org',
      url: 'https://lichess.org/',
      descHr: '100% besplatno, bez oglasa, bez registracije · Bullet / Blitz / Rapid / Chess960',
      descEn: '100% free, ad-free, anonymous play · Bullet / Blitz / Rapid / Chess960',
      color: Color(0xFF81B64C),
      badge: 'FREE',
    ),
    (
      name: 'PlayStrategy.org',
      url: 'https://playstrategy.org/',
      descHr: 'Besplatan open-source server za šah i sve varijante (960, Crazyhouse, King of the Hill).',
      descEn: 'Free open-source server for chess and variants.',
      color: Color(0xFF26C6DA),
      badge: 'FREE',
    ),
    (
      name: 'PyChess.org',
      url: 'https://www.pychess.org/',
      descHr: 'Besplatni server s brzim uparivanjem, varijantama i turnirima.',
      descEn: 'Free chess variants & live matchmaking server.',
      color: Color(0xFFE9C46A),
      badge: 'FREE',
    ),
    (
      name: 'Chess.com (Free)',
      url: 'https://www.chess.com/play/online',
      descHr: 'Najveći svjetski bazen igrača (besplatno igranje s računom).',
      descEn: 'World\'s largest player pool (free play with account).',
      color: Color(0xFF97AF8B),
      badge: 'FREE TIER',
    ),
    (
      name: 'FICS (FreeChess.org)',
      url: 'https://www.freechess.org/',
      descHr: 'Klasični besplatni internet šahovski server (od 1995.).',
      descEn: 'Classic Free Internet Chess Server.',
      color: Color(0xFFB39DDB),
      badge: 'CLASSIC',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppSettings>(
      valueListenable: StorageService.instance.settings,
      builder: (_, settings, _) {
        final s = AppStrings(settings.langCode);
        final hr = settings.isCroatian;

        return Scaffold(
          appBar: AppBar(
            title: Text(s.onlinePlay),
            actions: [
              IconButton(
                onPressed: _loadLive,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Text(
                  hr ? 'Besplatni online šahovski serveri' : 'Free Online Chess Servers',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.accentBright,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 8),
                ..._servers.map((srv) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: srv.color.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.public_rounded, color: srv.color),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(srv.name,
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceHigh,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                srv.badge,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: srv.color,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Text(
                          hr ? srv.descHr : srv.descEn,
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                        ),
                        trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                        onTap: () => SoundService.instance.openUrl(srv.url),
                      ),
                    )),
                const SizedBox(height: 12),
                Text(
                  hr ? '📺 Lichess TV uživo (tap za Stockfish 19 analizu)' : '📺 Live Lichess TV (tap to analyze)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.gold,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 8),
                if (_loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (_tvChannels.isEmpty)
                  Text(
                    hr ? 'Nema internet veze ili TV podaci nisu dostupni.' : 'No live TV data available (check internet).',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  )
                else
                  ..._tvChannels.take(10).map((ch) => Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: ListTile(
                          dense: true,
                          leading: const Icon(Icons.live_tv_rounded, color: AppColors.danger, size: 20),
                          title: Text(
                            '${ch['channel'].toString().toUpperCase()} · ${ch['title']} ${ch['name']}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          subtitle: Text('Elo ${ch['rating']}',
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                          trailing: const Icon(Icons.analytics_outlined, size: 19, color: AppColors.accentBright),
                          onTap: () async {
                            final game = await _svc.fetchLichessGameById(ch['gameId'].toString());
                            if (!context.mounted) return;
                            if (game != null) {
                              widget.onAnalyzeGame(game);
                              Navigator.pop(context);
                            } else {
                              SoundService.instance.openUrl('https://lichess.org/${ch['gameId']}');
                            }
                          },
                        ),
                      )),
                if (_broadcasts.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    hr ? '🏆 Turniri uživo (FIDE / Broadcasts)' : '🏆 Live GM Broadcasts',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.teal,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._broadcasts.map((b) => Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: ListTile(
                          dense: true,
                          leading: const Icon(Icons.emoji_events_rounded, color: AppColors.gold, size: 20),
                          title: Text(b['name'].toString(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                          trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                          onTap: () => SoundService.instance.openUrl(b['url'].toString()),
                        ),
                      )),
                ],
                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }
}
