import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patotas_app/features/matches/data/datasources/match_remote_datasource.dart';
import 'package:patotas_app/features/matches/domain/entities/match_models.dart';
import 'package:patotas_app/features/matches/domain/live_match_goals.dart';
import 'package:patotas_app/features/matches/presentation/providers/match_provider.dart';

class DelayedMatches extends MatchRemoteDataSource {
  DelayedMatches() : super(Dio());
  final firstHeader = Completer<Map<String, dynamic>?>();
  String? recordedMatch;
  String? clearedGoal;
  bool failClear = false;
  @override
  Future<List<MatchHeaderDto>> fetchUpcomingMatches(String groupId) async => [
        for (final id in ['primeira', 'segunda'])
          MatchHeaderDto(
              matchId: id,
              groupId: groupId,
              playedAt: DateTime(2026),
              placeName: id,
              status: 3,
              statusName: 'Started',
              stepKey: 'playing',
              canRewind: false),
      ];
  @override
  Future<Map<String, dynamic>?> fetchHeader(String groupId, String matchId) =>
      matchId == 'primeira'
          ? firstHeader.future
          : Future.value({'matchId': matchId, 'stepKey': 'playing'});
  @override
  Future<Map<String, dynamic>?> fetchMatchmaking(
          String groupId, String matchId) async =>
      {};
  @override
  Future<Map<String, dynamic>?> fetchMatchDetails(
          String groupId, String matchId) async =>
      {
        'teamAGoals': matchId == 'primeira' ? 5 : 1,
        'teamBGoals': 0,
        'goals': []
      };
  @override
  Future<void> publishMatchEvent(
      String groupId, String matchId, Map<String, dynamic> dto) async {
    recordedMatch = matchId;
  }

  @override
  Future<void> clearGoalAuthor(
      String groupId, String matchId, String goalId) async {
    if (failClear) throw StateError('Falha');
    recordedMatch = matchId;
    clearedGoal = goalId;
  }
}

void main() {
  test('limpar autor usa a partida selecionada e informa falha ao salvar',
      () async {
    final ds = DelayedMatches();
    ds.firstHeader.complete({'matchId': 'primeira', 'stepKey': 'playing'});
    final notifier = MatchNotifier(ds, 'grupo', true);
    addTearDown(notifier.dispose);
    await notifier.loadUpcoming();
    await notifier.selectMatch(1);
    expect(await notifier.clearGoalAuthor('gol-1'), isTrue);
    expect(ds.recordedMatch, 'segunda');
    expect(ds.clearedGoal, 'gol-1');
    ds.failClear = true;
    expect(await notifier.clearGoalAuthor('gol-2'), isFalse);
    expect(ds.clearedGoal, 'gol-1');
  });
  test('gols sem autor mantêm horário e não duplicam o contador', () {
    const recorded = MatchGoal(
        goalId: 'quick-id-abc', team: 1, time: '16:30', isOwnGoal: false);
    final goals = liveMatchGoals(
        identified: [],
        participants: [],
        scoreA: 2,
        scoreB: 0,
        quickA: 2,
        quickB: 0,
        quickGoals: [recorded]);
    expect(goals.length, 2);
    expect(goals.first.time, '16:30');
    expect(goals.last.goalId, 'quick-a-0');
  });
  test('retorno antigo não troca partida selecionada nem destino do gol',
      () async {
    final ds = DelayedMatches();
    final notifier = MatchNotifier(ds, 'grupo', true);
    addTearDown(notifier.dispose);
    final first = notifier.loadUpcoming();
    await Future<void>.delayed(Duration.zero);
    await notifier.selectMatch(1);
    expect(notifier.state.matchId, 'segunda');
    expect(notifier.state.teamAGoals, 1);
    ds.firstHeader.complete({'matchId': 'primeira', 'stepKey': 'playing'});
    await first;
    expect(notifier.state.matchId, 'segunda');
    expect(notifier.state.teamAGoals, 1);
    expect(await notifier.publishEvent('GolTimeA'), isTrue);
    expect(ds.recordedMatch, 'segunda');
    notifier.clearSelection();
    expect(notifier.state.matchId, isNull);
  });

  test(
      'compatibilidade com API antiga inclui gols sem autor quando é possível identificar os times',
      () {
    const p = MatchPlayerInfo(
        matchPlayerId: 'mp',
        playerId: 'p',
        playerName: 'Autor',
        isGoalkeeper: false,
        isGuest: false,
        team: 1,
        inviteResponse: InviteResponse.accepted);
    const goal = MatchGoal(
        goalId: 'g', scorerMatchPlayerId: 'mp', team: 0, isOwnGoal: false);
    final goals = liveMatchGoals(
        identified: [goal],
        participants: [p],
        scoreA: 1,
        scoreB: 2,
        quickA: null,
        quickB: null);
    expect(goals.length, 3);
    expect(goals.where((g) => g.goalId.startsWith('inferred-b-')).length, 2);
    final inconsistent = liveMatchGoals(
        identified: [goal],
        participants: [p],
        scoreA: 0,
        scoreB: 1,
        quickA: null,
        quickB: null);
    expect(inconsistent, [goal]);
    final explicit = liveMatchGoals(
        identified: [goal],
        participants: [p],
        scoreA: 1,
        scoreB: 1,
        quickA: 0,
        quickB: 1);
    expect(explicit.last.goalId, 'quick-b-0');
  });
}
