import 'entities/match_models.dart';

/// APIs antigas só retornam o placar e os gols com autor. Quando todos os
/// autores têm time identificado, a diferença indica gols sem autor.
List<MatchGoal> liveMatchGoals({
  required List<MatchGoal> identified,
  required List<MatchPlayerInfo> participants,
  required int? scoreA,
  required int? scoreB,
  required int? quickA,
  required int? quickB,
  List<MatchGoal> quickGoals = const [],
}) {
  var a = quickA;
  var b = quickB;
  if ((a == null || b == null) && scoreA != null && scoreB != null) {
    var knownA = 0;
    var knownB = 0;
    var allKnown = true;
    for (final goal in identified) {
      final scorer = participants
          .where((p) =>
              (goal.scorerMatchPlayerId != null &&
                  p.matchPlayerId == goal.scorerMatchPlayerId) ||
              (goal.scorerPlayerId != null &&
                  p.playerId == goal.scorerPlayerId))
          .firstOrNull;
      var team = scorer?.team ?? goal.team;
      if (team != 1 && team != 2) {
        allKnown = false;
        break;
      }
      if (goal.isOwnGoal) team = team == 1 ? 2 : 1;
      if (team == 1) {
        knownA++;
      } else {
        knownB++;
      }
    }
    if (allKnown && scoreA >= knownA && scoreB >= knownB) {
      a ??= scoreA - knownA;
      b ??= scoreB - knownB;
    }
  }
  return [
    ...identified,
    ...quickGoals,
    for (var i = 0;
        i < (a ?? 0) - quickGoals.where((g) => g.team == 1).length;
        i++)
      MatchGoal(
          goalId: '${quickA == null ? 'inferred' : 'quick'}-a-$i',
          team: 1,
          isOwnGoal: false),
    for (var i = 0;
        i < (b ?? 0) - quickGoals.where((g) => g.team == 2).length;
        i++)
      MatchGoal(
          goalId: '${quickB == null ? 'inferred' : 'quick'}-b-$i',
          team: 2,
          isOwnGoal: false),
  ];
}
