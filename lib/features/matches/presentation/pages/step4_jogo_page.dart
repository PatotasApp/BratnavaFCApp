import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../shared/presentation/widgets/prototype_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/presentation/widgets/group_icon_renderer.dart';
import '../../../auth/presentation/providers/account_store.dart';
import '../../../championships/presentation/widgets/championship_live_game.dart';
import '../../../group_settings/presentation/providers/group_settings_provider.dart';
import '../../../replays/presentation/providers/replay_access_provider.dart';
import '../../domain/goal_time.dart';
import '../../domain/entities/match_models.dart';
import '../providers/match_provider.dart';
import '../widgets/goal_entry_row.dart';

class Step4JogoPage extends ConsumerStatefulWidget {
  const Step4JogoPage({super.key});

  @override
  ConsumerState<Step4JogoPage> createState() => _Step4State();
}

class _Step4State extends ConsumerState<Step4JogoPage> {
  static const _defaultMatchMinutes = 60;

  int _goalSeconds = 0;
  String? _scorerMpId;
  String? _assistMpId;
  bool _isOwnGoal = false;
  String? _editingGoalId;
  String? _publishingReplayType;

  @override
  void initState() {
    super.initState();
  }

  int _currentElapsedSeconds([MatchState? match]) {
    final MatchState current = match ?? ref.read(matchNotifierProvider);
    var elapsed = current.gameClockElapsedSeconds;
    final runningSince = current.gameClockRunningSinceUtc;
    if (runningSince != null) {
      elapsed += DateTime.now().difference(runningSince).inSeconds;
    }
    return elapsed.clamp(0, current.gameClockDurationSeconds);
  }

  int _currentGoalTime([MatchState? match]) {
    final MatchState current = match ?? ref.read(matchNotifierProvider);
    final start = current.actualStartTime ?? current.playedAt ?? DateTime.now();
    return calculateGoalClockValue(start, _currentElapsedSeconds(current));
  }

  bool get _isAdmin {
    final acc = ref.read(accountStoreProvider).activeAccount;
    final gid = acc?.activeGroupId ?? '';
    return gid.isNotEmpty && (acc?.isGroupAdmin(gid) ?? false);
  }

  void _resetGoalForm() {
    setState(() {
      _editingGoalId = null;
      _goalSeconds = _currentGoalTime();
      _scorerMpId = null;
      _assistMpId = null;
      _isOwnGoal = false;
    });
  }

  void _editGoal(MatchGoal goal, List<MatchPlayerInfo> allPlayers) {
    var seconds = 0;
    if (goal.time != null) {
      final parts = goal.time!.split(':');
      if (parts.length >= 2) {
        seconds =
            (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
      }
    }
    final scorerMpId = goal.scorerMatchPlayerId ??
        allPlayers
            .where((p) => p.playerId == goal.scorerPlayerId)
            .firstOrNull
            ?.matchPlayerId;
    final assistMpId = goal.assistMatchPlayerId ??
        allPlayers
            .where((p) => p.playerId == goal.assistPlayerId)
            .firstOrNull
            ?.matchPlayerId;
    setState(() {
      _editingGoalId = goal.goalId;
      _goalSeconds = seconds;
      _scorerMpId = scorerMpId;
      _assistMpId = assistMpId;
      _isOwnGoal = goal.isOwnGoal;
    });
  }

  Future<void> _endMatch() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Finalizar partida?'),
        content: const Text(
          'Deseja realmente finalizar esta partida? Depois disso, não será possível voltar para a etapa de jogo. Você ainda poderá registrar o placar e o MVP no pós-jogo.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.rose500),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sim, finalizar'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await ref.read(matchNotifierProvider.notifier).endMatch();
  }

  Future<bool> _triggerReplay(
    String eventType, {
    bool showFeedback = true,
    DateTime? eventTime,
    bool replayOnly = false,
  }) async {
    if (_publishingReplayType != null) return false;
    setState(() => _publishingReplayType = eventType);
    try {
      final published = await ref.read(matchNotifierProvider.notifier).publishEvent(
          eventType,
          eventTime: eventTime ?? DateTime.now().toUtc(),
          goalTime:
              '${(_currentGoalTime() ~/ 60).toString().padLeft(2, '0')}:${(_currentGoalTime() % 60).toString().padLeft(2, '0')}',
          replayOnly: replayOnly);
      if (mounted && showFeedback) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              published
                  ? eventType == 'Jogada'
                      ? 'Jogada registrada. Pronto para a próxima.'
                      : 'Gol registrado. Pronto para o próximo.'
                  : 'Não foi possível registrar o lance. Tente novamente.',
            ),
          ),
        );
      }
      if (published) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      return published;
    } finally {
      if (mounted) {
        setState(() => _publishingReplayType = null);
      }
    }
  }

  Future<bool> _saveGoal(List<MatchPlayerInfo> players) async {
    if (_scorerMpId == null) return false;
    final scorer =
        players.where((p) => p.matchPlayerId == _scorerMpId).firstOrNull;
    if (scorer == null) return false;
    final assist = _assistMpId != null
        ? players.where((p) => p.matchPlayerId == _assistMpId).firstOrNull
        : null;
    final timeStr =
        '${(_goalSeconds ~/ 60).toString().padLeft(2, '0')}:${(_goalSeconds % 60).toString().padLeft(2, '0')}';

    final saved = _editingGoalId != null
        ? await ref.read(matchNotifierProvider.notifier).updateGoal(
              goalId: _editingGoalId!,
              scorerPlayerId: scorer.playerId,
              assistPlayerId: assist?.playerId,
              time: timeStr,
              isOwnGoal: _isOwnGoal,
            )
        : await ref.read(matchNotifierProvider.notifier).addGoal(
              scorerPlayerId: scorer.playerId,
              assistPlayerId: assist?.playerId,
              time: timeStr,
              isOwnGoal: _isOwnGoal,
            );
    if (saved) _resetGoalForm();
    return saved;
  }

  Future<void> _openQuickGoalSheet(
    List<MatchPlayerInfo> players, {
    MatchGoal? editingGoal,
    int? creditedTeam,
  }) async {
    final clickedAt = DateTime.now().toUtc();
    if (editingGoal == null) {
      _resetGoalForm();
    } else {
      _editGoal(editingGoal, players);
    }

    if (!mounted) return;
    final match = ref.read(matchNotifierProvider);
    final author = editingGoal == null
        ? null
        : players
            .where((p) =>
                (editingGoal.scorerMatchPlayerId != null &&
                    p.matchPlayerId == editingGoal.scorerMatchPlayerId) ||
                (editingGoal.scorerPlayerId != null &&
                    p.playerId == editingGoal.scorerPlayerId))
            .firstOrNull;
    final authorTeam = author?.team;
    final editingTeam = authorTeam == 1 || authorTeam == 2
        ? (editingGoal!.isOwnGoal ? (authorTeam == 1 ? 2 : 1) : authorTeam)
        : null;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.transparent,
      builder: (context) => _QuickGoalSheet(
        players: players,
        initialSeconds: _goalSeconds,
        currentGoalTime: _currentGoalTime,
        initialScorerMpId: _scorerMpId,
        initialAssistMpId: _assistMpId,
        initialOwnGoal: _isOwnGoal,
        editing: editingGoal != null,
        creditedTeam: creditedTeam ?? editingTeam,
        teamAName: match.teamAColor?.name ?? 'Time A',
        teamBName: match.teamBColor?.name ?? 'Time B',
        teamAColor: match.teamAColor?.color ?? AppColors.infoLight,
        teamBColor: match.teamBColor?.color ?? AppColors.rose500,
        onSave: (scorer, assist, seconds, isOwnGoal) async {
          if (ref.read(matchNotifierProvider).matchId != match.matchId) {
            return false;
          }
          setState(() {
            _scorerMpId = scorer.matchPlayerId;
            _assistMpId = assist?.matchPlayerId;
            _goalSeconds = seconds;
            _isOwnGoal = isOwnGoal;
          });
          final quickTeam = editingGoal?.goalId.startsWith('quick-') == true
              ? editingGoal!.team
              : null;
          final saved = quickTeam == null
              ? await _saveGoal(players)
              : await ref.read(matchNotifierProvider.notifier).changeQuickGoal(
                  quickTeam,
                  quickGoalId: editingGoal!.goalId.startsWith('quick-id-')
                      ? editingGoal.goalId.substring(9)
                      : null,
                  goal: {
                      'scorerPlayerId': scorer.playerId,
                      if (assist != null) 'assistPlayerId': assist.playerId,
                      'time': editingGoal.time == null
                          ? null
                          : '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}',
                      'isOwnGoal': isOwnGoal,
                    });
          if (saved && editingGoal == null && creditedTeam != null) {
            // O placar já foi alterado pelo gol detalhado; só registra o vídeo.
            await _triggerReplay(creditedTeam == 1 ? 'GolTimeA' : 'GolTimeB',
                showFeedback: false, eventTime: clickedAt, replayOnly: true);
          }
          return saved;
        },
        onSkipScorer: creditedTeam == null || editingGoal != null
            ? null
            : () => ref.read(matchNotifierProvider).matchId != match.matchId
                ? Future.value(false)
                : _triggerReplay(
                    creditedTeam == 1 ? 'GolTimeA' : 'GolTimeB',
                    showFeedback: false,
                    eventTime: clickedAt,
                  ),
        onClearAuthor: editingGoal == null
            ? null
            : () {
                if (ref.read(matchNotifierProvider).matchId != match.matchId) {
                  return Future.value(false);
                }
                if (editingGoal.goalId.startsWith('quick-')) {
                  return Future.value(true);
                }
                return ref
                    .read(matchNotifierProvider.notifier)
                    .clearGoalAuthor(editingGoal.goalId);
              },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(matchNotifierProvider);
    final acc = ref.watch(accountStoreProvider).activeAccount;
    final gid = acc?.activeGroupId ?? '';
    final replayCapability = ref.watch(activeGroupReplayCapabilityProvider);
    final hasReplayCapture = replayCapability.valueOrNull ?? false;
    final goalActionsReady =
        replayCapability.hasValue && !replayCapability.hasError;
    final icons =
        GroupIcons.from(ref.watch(groupSettingsProvider(gid)).valueOrNull);

    final participants = s.participants.isNotEmpty
        ? s.participants
        : [
            ..._playersForTeam(teamPlayers: s.teamAPlayers, team: 1),
            ..._playersForTeam(teamPlayers: s.teamBPlayers, team: 2),
          ];
    final teamAPlayers = participants.where((p) => p.team == 1).toList();
    final teamBPlayers = participants.where((p) => p.team == 2).toList();
    final allPlayers = [...teamAPlayers, ...teamBPlayers];

    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              RefreshIndicator(
                onRefresh: () =>
                    ref.read(matchNotifierProvider.notifier).refresh(),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LiveScoreBoard(
                        liveLabel: 'Partida em andamento',
                        teamAName: s.teamAColor?.name ?? 'Time A',
                        teamBName: s.teamBColor?.name ?? 'Time B',
                        teamAColor: s.teamAColor?.color ?? AppColors.emerald700,
                        teamBColor: s.teamBColor?.color ?? AppColors.rose500,
                        teamAGoals: s.teamAGoals ?? 0,
                        teamBGoals: s.teamBGoals ?? 0,
                      ),
                      const SizedBox(height: 12),
                      LiveGameClockCard(
                        gameId: 'match:${s.matchId ?? 'current'}',
                        defaultMinutes: _defaultMatchMinutes,
                        canControl: _isAdmin,
                        clock: ChampionshipGameClock(
                          totalSeconds: s.gameClockDurationSeconds,
                          elapsedBefore:
                              Duration(seconds: s.gameClockElapsedSeconds),
                          runningSince: s.gameClockRunningSinceUtc,
                        ),
                        onPlay: s.mutating
                            ? null
                            : () => ref
                                .read(matchNotifierProvider.notifier)
                                .updateGameClock('play'),
                        onPause: s.mutating
                            ? null
                            : () => ref
                                .read(matchNotifierProvider.notifier)
                                .updateGameClock('pause'),
                        onReset: s.mutating
                            ? null
                            : () => ref
                                .read(matchNotifierProvider.notifier)
                                .updateGameClock('reset'),
                        onSet: (duration, elapsed) => ref
                            .read(matchNotifierProvider.notifier)
                            .updateGameClock(
                              'set',
                              durationSeconds: duration,
                              elapsedSeconds: elapsed,
                            )
                            .then((_) {}),
                      ),
                      ...[
                        const SizedBox(height: 12),
                        _LiveActionsPanel(
                          publishingType: _publishingReplayType,
                          hasReplayCapture: hasReplayCapture,
                          replayCapabilityLoading:
                              !goalActionsReady && !replayCapability.hasError,
                          onRetryReplayCapability: replayCapability.hasError
                              ? () => ref.invalidate(groupSettingsProvider(
                                  ref.read(activeReplayGroupIdProvider)))
                              : null,
                          teamAName: s.teamAColor?.name ?? 'Time A',
                          teamBName: s.teamBColor?.name ?? 'Time B',
                          teamAColor: s.teamAColor?.color,
                          teamBColor: s.teamBColor?.color,
                          onGolA: s.mutating || !goalActionsReady
                              ? null
                              : () => hasReplayCapture
                                  ? _triggerReplay('GolTimeA',
                                      eventTime: DateTime.now().toUtc())
                                  : _openQuickGoalSheet(allPlayers,
                                      creditedTeam: 1),
                          onGolB: s.mutating || !goalActionsReady
                              ? null
                              : () => hasReplayCapture
                                  ? _triggerReplay('GolTimeB',
                                      eventTime: DateTime.now().toUtc())
                                  : _openQuickGoalSheet(allPlayers,
                                      creditedTeam: 2),
                          onJogada: () => _triggerReplay('Jogada'),
                          canPublishPlay: _isAdmin,
                        ),
                        const SizedBox(height: 16),
                      ],
                      // Gols ao vivo: aparece sempre, mesmo vazio, para quem
                      // registra saber onde conferir e corrigir cada gol.
                      PrototypeSectionTitle(
                        title: 'Gols registrados',
                        count: '${s.goals.length}',
                      ),
                      const SizedBox(height: 8),
                      if (s.goals.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            _isAdmin
                                ? 'Nenhum gol registrado ainda.'
                                : 'Nenhum gol registrado ainda.',
                            style: const TextStyle(
                                fontSize: 13, color: AppColors.slate500),
                          ),
                        ),
                      if (s.goals.isNotEmpty) ...[
                        ...s.goals.map(
                          (g) => GoalEntryRow(
                            goal: g,
                            teamAName: s.teamAColor?.name ?? 'Time A',
                            teamBName: s.teamBColor?.name ?? 'Time B',
                            teamAColor: s.teamAColor?.color,
                            teamBColor: s.teamBColor?.color,
                            participants: allPlayers,
                            icons: icons,
                            // Durante o jogo, membros também podem corrigir gols.
                            isAdmin: true,
                            loading: s.mutating,
                            onEdit: !g.goalId.startsWith('inferred-')
                                ? () => _openQuickGoalSheet(
                                      allPlayers,
                                      editingGoal: g,
                                      creditedTeam:
                                          g.goalId.startsWith('quick-')
                                              ? g.team
                                              : null,
                                    )
                                : null,
                            onRemove: !g.goalId.startsWith('inferred-')
                                ? () => g.goalId.startsWith('quick-')
                                    ? ref
                                        .read(matchNotifierProvider.notifier)
                                        .changeQuickGoal(g.team,
                                            quickGoalId:
                                                g.goalId.startsWith('quick-id-')
                                                    ? g.goalId.substring(9)
                                                    : null)
                                    : ref
                                        .read(matchNotifierProvider.notifier)
                                        .removeGoal(g.goalId)
                                : null,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_isAdmin)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.rose500,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 14),
                  ),
                  onPressed: s.mutating ? null : _endMatch,
                  icon: s.mutating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.onDark),
                        )
                      : const Icon(Icons.stop_circle_outlined),
                  label: const Text('Encerrar partida'),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

List<MatchPlayerInfo> _playersForTeam({
  required List<MatchPlayerInfo> teamPlayers,
  required int team,
}) {
  return teamPlayers
      .map(
        (p) => MatchPlayerInfo(
          matchPlayerId: p.matchPlayerId,
          playerId: p.playerId,
          playerName: p.playerName,
          isGoalkeeper: p.isGoalkeeper,
          isGuest: p.isGuest,
          team: team,
          inviteResponse: p.inviteResponse,
          absenceType: p.absenceType,
          absenceDescription: p.absenceDescription,
          didNotPlay: p.didNotPlay,
          isMvp: p.isMvp,
        ),
      )
      .toList();
}

class _QuickGoalSheet extends StatefulWidget {
  final List<MatchPlayerInfo> players;
  final int initialSeconds;
  final int Function() currentGoalTime;
  final String? initialScorerMpId;
  final String? initialAssistMpId;
  final bool initialOwnGoal;
  final bool editing;
  final int? creditedTeam;
  final String teamAName;
  final String teamBName;
  final Color teamAColor;
  final Color teamBColor;
  final Future<bool> Function(
    MatchPlayerInfo scorer,
    MatchPlayerInfo? assist,
    int minute,
    bool isOwnGoal,
  ) onSave;
  final Future<bool> Function()? onSkipScorer;
  final Future<bool> Function()? onClearAuthor;

  const _QuickGoalSheet({
    required this.players,
    required this.initialSeconds,
    required this.currentGoalTime,
    required this.initialScorerMpId,
    required this.initialAssistMpId,
    required this.initialOwnGoal,
    required this.editing,
    required this.creditedTeam,
    required this.teamAName,
    required this.teamBName,
    required this.teamAColor,
    required this.teamBColor,
    required this.onSave,
    required this.onSkipScorer,
    required this.onClearAuthor,
  });

  @override
  State<_QuickGoalSheet> createState() => _QuickGoalSheetState();
}

class _QuickGoalSheetState extends State<_QuickGoalSheet> {
  late String? _scorerMpId;
  late String? _assistMpId;
  late bool _isOwnGoal;
  late bool _choosingAssist;
  bool _saving = false;
  bool _cleared = false;

  @override
  void initState() {
    super.initState();
    _scorerMpId = widget.initialScorerMpId;
    _assistMpId = widget.initialAssistMpId;
    _isOwnGoal = widget.initialOwnGoal;
    _choosingAssist = _scorerMpId != null;
  }

  MatchPlayerInfo? get _scorer => widget.players
      .where((player) => player.matchPlayerId == _scorerMpId)
      .firstOrNull;

  List<MatchPlayerInfo> get _assistPlayers {
    final scorer = _scorer;
    if (scorer == null) return const [];
    return widget.players
        .where(
          (player) =>
              player.team ==
                  (_isOwnGoal ? (scorer.team == 1 ? 2 : 1) : scorer.team) &&
              player.matchPlayerId != scorer.matchPlayerId,
        )
        .toList();
  }

  int? get _scorerTeam {
    final creditedTeam = widget.creditedTeam;
    if (creditedTeam == null) return null;
    return _isOwnGoal ? (creditedTeam == 1 ? 2 : 1) : creditedTeam;
  }

  List<MatchPlayerInfo> get _scorerPlayers {
    final team = _scorerTeam;
    if (team == null) return widget.players;
    return widget.players.where((player) => player.team == team).toList();
  }

  Color _teamColor(int team) =>
      team == 1 ? widget.teamAColor : widget.teamBColor;

  String _teamName(int team) => team == 1 ? widget.teamAName : widget.teamBName;

  void _selectScorer(MatchPlayerInfo player) {
    setState(() {
      _cleared = false;
      _scorerMpId = player.matchPlayerId;
      _assistMpId = null;
      _choosingAssist = true;
    });
  }

  Future<void> _save([MatchPlayerInfo? assist]) async {
    final scorer = _scorer;
    if (scorer == null) {
      final clearAuthor = widget.onClearAuthor;
      if (clearAuthor == null) return;
      setState(() => _saving = true);
      try {
        final saved = await clearAuthor();
        if (!mounted) return;
        if (saved) {
          Navigator.of(context).pop();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content:
                  Text('Não foi possível salvar o gol. Tente novamente.')));
        }
      } finally {
        if (mounted) setState(() => _saving = false);
      }
      return;
    }
    final selectedAssist = assist ??
        widget.players
            .where((player) => player.matchPlayerId == _assistMpId)
            .firstOrNull;
    final time =
        widget.editing ? widget.initialSeconds : widget.currentGoalTime();

    setState(() => _saving = true);
    try {
      final saved =
          await widget.onSave(scorer, selectedAssist, time, _isOwnGoal);
      if (!mounted) return;
      if (!saved) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível registrar o gol. Tente novamente.'),
          ),
        );
        return;
      }
      if (widget.editing || widget.creditedTeam != null) {
        Navigator.of(context).pop();
        return;
      }

      setState(() {
        _scorerMpId = null;
        _assistMpId = null;
        _isOwnGoal = false;
        _choosingAssist = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gol registrado. Pronto para o próximo.'),
          duration: Duration(milliseconds: 1200),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _skipScorer() async {
    final onSkipScorer = widget.onSkipScorer;
    if (onSkipScorer == null || _saving) return;
    setState(() => _saving = true);
    try {
      final saved = await onSkipScorer();
      if (!mounted) return;
      if (saved) {
        Navigator.of(context).pop();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível registrar o gol. Tente novamente.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scorer = _scorer;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(maxHeight: screenHeight * .82),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.outlineVariant,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Icon(Icons.sports_soccer_rounded, color: colors.primary),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      widget.creditedTeam == null
                          ? 'Quem marcou o gol?'
                          : _isOwnGoal
                              ? 'Quem marcou contra?'
                              : 'Gol do ${_teamName(widget.creditedTeam!)}',
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                widget.editing
                    ? 'Edite o autor ou a assistência e salve.'
                    : 'Selecione o autor e, se houver, a assistência. Nada é salvo antes da confirmação.',
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
              ),
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerLeft,
                child: FilterChip(
                  label: const Text('Gol contra'),
                  selected: _isOwnGoal,
                  onSelected: _saving
                      ? null
                      : (value) => setState(() {
                            _isOwnGoal = value;
                            _scorerMpId = null;
                            _assistMpId = null;
                            _choosingAssist = false;
                          }),
                  selectedColor: AppColors.rose500.withValues(alpha: .15),
                  checkmarkColor: AppColors.rose500,
                ),
              ),
              const SizedBox(height: 10),
              if (_cleared && widget.editing)
                Column(children: [
                  Text('Autor não identificado',
                      style: TextStyle(color: colors.onSurfaceVariant)),
                  TextButton(
                      onPressed: _saving
                          ? null
                          : () => setState(() => _cleared = false),
                      child: const Text('Escolher autor')),
                ])
              else if (_choosingAssist && scorer != null)
                _AssistPicker(
                  scorer: scorer,
                  players: _assistPlayers,
                  scorerColor: _teamColor(scorer.team),
                  assistColor: _teamColor(
                    _isOwnGoal ? (scorer.team == 1 ? 2 : 1) : scorer.team,
                  ),
                  teamName: _teamName(
                    _isOwnGoal ? (scorer.team == 1 ? 2 : 1) : scorer.team,
                  ),
                  isOwnGoal: _isOwnGoal,
                  saving: _saving,
                  selectedAssistMpId: _assistMpId,
                  onSelect: (player) => setState(() {
                    _assistMpId = _assistMpId == player.matchPlayerId
                        ? null
                        : player.matchPlayerId;
                  }),
                )
              else if (widget.creditedTeam != null)
                _SingleTeamGoalPicker(
                  title: _teamName(_scorerTeam!),
                  color: _teamColor(_scorerTeam!),
                  players: _scorerPlayers,
                  selectedScorerMpId: _scorerMpId,
                  disabled: _saving,
                  isOwnGoal: _isOwnGoal,
                  onSelect: _selectScorer,
                )
              else
                _ScorerPicker(
                  teamA: widget.players
                      .where((player) => player.team == 1)
                      .toList(),
                  teamB: widget.players
                      .where((player) => player.team == 2)
                      .toList(),
                  teamAName: widget.teamAName,
                  teamBName: widget.teamBName,
                  teamAColor: widget.teamAColor,
                  teamBColor: widget.teamBColor,
                  selectedScorerMpId: _scorerMpId,
                  disabled: _saving,
                  onSelect: _selectScorer,
                ),
              const SizedBox(height: 18),
              Row(
                children: [
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                              _scorerMpId = null;
                              _assistMpId = null;
                              _isOwnGoal = false;
                              _choosingAssist = false;
                              _cleared = widget.editing;
                            }),
                    child: const Text('Limpar'),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed:
                        _saving ? null : () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _saving ||
                            (scorer == null &&
                                widget.onSkipScorer == null &&
                                widget.onClearAuthor == null)
                        ? null
                        : () => scorer == null && !widget.editing
                            ? _skipScorer()
                            : _save(),
                    icon: _saving
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onDark,
                            ),
                          )
                        : const Icon(Icons.check_rounded),
                    label: const Text('Salvar'),
                  ),
                ],
              ),
              if (scorer == null && widget.onSkipScorer != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Sem jogador selecionado, o gol será salvo apenas no placar.',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ScorerPicker extends StatelessWidget {
  final List<MatchPlayerInfo> teamA;
  final List<MatchPlayerInfo> teamB;
  final String teamAName;
  final String teamBName;
  final Color teamAColor;
  final Color teamBColor;
  final String? selectedScorerMpId;
  final bool disabled;
  final ValueChanged<MatchPlayerInfo> onSelect;

  const _ScorerPicker({
    required this.teamA,
    required this.teamB,
    required this.teamAName,
    required this.teamBName,
    required this.teamAColor,
    required this.teamBColor,
    required this.selectedScorerMpId,
    required this.disabled,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
            child: _TeamGoalPicker(
                title: teamAName,
                color: teamAColor,
                players: teamA,
                selectedId: selectedScorerMpId,
                disabled: disabled,
                onSelect: onSelect)),
        const SizedBox(width: 12),
        Expanded(
            child: _TeamGoalPicker(
                title: teamBName,
                color: teamBColor,
                players: teamB,
                selectedId: selectedScorerMpId,
                disabled: disabled,
                onSelect: onSelect)),
      ],
    );
  }
}

class _SingleTeamGoalPicker extends StatelessWidget {
  final String title;
  final Color color;
  final List<MatchPlayerInfo> players;
  final String? selectedScorerMpId;
  final bool disabled;
  final bool isOwnGoal;
  final ValueChanged<MatchPlayerInfo> onSelect;

  const _SingleTeamGoalPicker({
    required this.title,
    required this.color,
    required this.players,
    required this.selectedScorerMpId,
    required this.disabled,
    required this.isOwnGoal,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TeamGoalPicker(
          title: isOwnGoal ? '$title - gol contra' : title,
          color: color,
          players: players,
          selectedId: selectedScorerMpId,
          disabled: disabled,
          onSelect: onSelect,
        ),
      ],
    );
  }
}

class _TeamGoalPicker extends StatelessWidget {
  final String title;
  final Color color;
  final List<MatchPlayerInfo> players;
  final String? selectedId;
  final bool disabled;
  final ValueChanged<MatchPlayerInfo> onSelect;

  const _TeamGoalPicker({
    required this.title,
    required this.color,
    required this.players,
    required this.selectedId,
    required this.disabled,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title.toUpperCase(),
            style: TextStyle(
                color: _visibleTeamColor(context, color),
                fontWeight: FontWeight.w800,
                fontSize: 11,
                letterSpacing: .5)),
        const SizedBox(height: 8),
        ...players.map((player) => _GoalPlayerButton(
            player: player,
            color: color,
            selected: player.matchPlayerId == selectedId,
            disabled: disabled,
            onTap: () => onSelect(player))),
      ],
    );
  }
}

class _AssistPicker extends StatelessWidget {
  final MatchPlayerInfo scorer;
  final List<MatchPlayerInfo> players;
  final Color scorerColor;
  final Color assistColor;
  final String teamName;
  final bool isOwnGoal;
  final bool saving;
  final String? selectedAssistMpId;
  final ValueChanged<MatchPlayerInfo> onSelect;

  const _AssistPicker({
    required this.scorer,
    required this.players,
    required this.scorerColor,
    required this.assistColor,
    required this.teamName,
    required this.isOwnGoal,
    required this.saving,
    required this.selectedAssistMpId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Autor do gol',
          style: TextStyle(
            color: _visibleTeamColor(context, scorerColor),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        _GoalPlayerButton(
          player: scorer,
          color: scorerColor,
          selected: true,
          disabled: true,
          onTap: () {},
        ),
        const SizedBox(height: 6),
        Text(
          isOwnGoal
              ? 'Participação no lance (opcional) · $teamName'
              : 'Assistência (opcional) · $teamName',
          style: TextStyle(
            color: _visibleTeamColor(context, assistColor),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: players
              .map((player) => _GoalPlayerButton(
                  player: player,
                  color: assistColor,
                  selected: player.matchPlayerId == selectedAssistMpId,
                  disabled: saving,
                  compact: true,
                  onTap: () => onSelect(player)))
              .toList(),
        ),
      ],
    );
  }
}

// Uniformes claros ou escuros podem se confundir com o fundo do tema.
Color _visibleTeamColor(BuildContext context, Color color) {
  final foreground = color.computeLuminance();
  final background = Theme.of(context).colorScheme.surface.computeLuminance();
  final contrast = (foreground > background)
      ? (foreground + .05) / (background + .05)
      : (background + .05) / (foreground + .05);
  return contrast >= 3 ? color : Theme.of(context).colorScheme.onSurfaceVariant;
}

class _GoalPlayerButton extends StatelessWidget {
  final MatchPlayerInfo player;
  final Color color;
  final bool selected;
  final bool disabled;
  final bool compact;
  final VoidCallback onTap;

  const _GoalPlayerButton({
    required this.player,
    required this.color,
    required this.selected,
    required this.disabled,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 0 : 8),
      child: Material(
        color:
            selected ? context.appSuccessContainer : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: disabled ? null : onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: compact ? const BoxConstraints(minWidth: 128) : null,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? context.appSuccess : colors.outlineVariant,
              ),
            ),
            child: Row(
              mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
              children: [
                Icon(Icons.person_rounded,
                    size: 16,
                    color: selected
                        ? context.appSuccess
                        : _visibleTeamColor(context, color)),
                const SizedBox(width: 7),
                Flexible(
                    child: Text(player.playerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: selected
                                ? context.appSuccess
                                : colors.onSurface,
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5))),
                if (selected) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.check_circle, size: 16, color: context.appSuccess),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LiveActionsPanel extends StatelessWidget {
  final String? publishingType;
  final bool hasReplayCapture;
  final bool replayCapabilityLoading;
  final VoidCallback? onRetryReplayCapability;
  final String teamAName;
  final String teamBName;
  final Color? teamAColor;
  final Color? teamBColor;
  final VoidCallback? onGolA;
  final VoidCallback? onGolB;
  final VoidCallback onJogada;
  final bool canPublishPlay;

  const _LiveActionsPanel({
    required this.publishingType,
    required this.hasReplayCapture,
    required this.replayCapabilityLoading,
    required this.onRetryReplayCapability,
    required this.teamAName,
    required this.teamBName,
    required this.teamAColor,
    required this.teamBColor,
    required this.onGolA,
    required this.onGolB,
    required this.onJogada,
    required this.canPublishPlay,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = publishingType != null;
    final theme = Theme.of(context);
    return PrototypeCard(
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.bolt_rounded,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Registro rápido',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      Text(
                        replayCapabilityLoading
                            ? 'Verificando os recursos da patota...'
                            : onRetryReplayCapability != null
                                ? 'Não foi possível verificar os recursos da patota.'
                                : hasReplayCapture
                                    ? 'Toque no time para registrar o gol e pedir o replay.'
                                    : 'Toque no time, identifique o gol ou pule as etapas.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (onRetryReplayCapability != null)
              TextButton(
                onPressed: onRetryReplayCapability,
                child: const Text('Tentar novamente'),
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _ReplayButton(
                    label: 'Gol $teamAName',
                    color: teamAColor ?? AppColors.emerald700,
                    loading: publishingType == 'GolTimeA',
                    disabled: disabled || onGolA == null,
                    icon: Icons.sports_soccer_rounded,
                    onPressed: onGolA ?? () {},
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ReplayButton(
                    label: 'Gol $teamBName',
                    color: teamBColor ?? AppColors.rose500,
                    loading: publishingType == 'GolTimeB',
                    disabled: disabled || onGolB == null,
                    icon: Icons.sports_soccer_rounded,
                    onPressed: onGolB ?? () {},
                  ),
                ),
              ],
            ),
            if (canPublishPlay && hasReplayCapture) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: _ReplayButton(
                  label: 'Jogada',
                  color: theme.colorScheme.primary,
                  loading: publishingType == 'Jogada',
                  disabled: disabled,
                  icon: Icons.videocam_rounded,
                  onPressed: onJogada,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReplayButton extends StatelessWidget {
  final String label;
  final Color color;
  final bool loading;
  final bool disabled;
  final IconData icon;
  final VoidCallback onPressed;

  const _ReplayButton({
    required this.label,
    required this.color,
    required this.loading,
    required this.disabled,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isLightColor = color.computeLuminance() > 0.6;
    final foregroundColor =
        isLightColor ? AppColors.slate900 : AppColors.onDark;

    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: foregroundColor,
        side: isLightColor ? const BorderSide(color: AppColors.slate300) : null,
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: disabled ? null : onPressed,
      icon: loading
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: foregroundColor),
            )
          : Icon(icon, size: 18),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    );
  }
}
