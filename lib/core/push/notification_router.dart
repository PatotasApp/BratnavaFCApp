/// Computa a rota interna do app para um determinado tipo de notificação.
///
/// [type]  campo `type` do payload FCM ou da entidade UserNotification.
/// [data]  mapa flat com IDs associados (matchId, groupId, pollId, etc.).
///         No FCM, vem diretamente de `message.data`.
///         No inbox, vem de `AppNotification.dataJson`.
///
/// Retorna uma string de rota GoRouter (ex: '/app/matches?matchId=xxx'),
/// ou '/app' como fallback genérico.
String notificationRoute(String type, Map<String, dynamic> data) {
  final matchId = data['matchId'] as String?;
  final groupId = data['groupId'] as String?;

  switch (type) {
    case 'championship_invite':
    case 'championship_updated':
    case 'championship_cancelled':
    case 'championship_teams':
    case 'championship_started':
    case 'championship_finished':
      final championshipId = data['championshipId'] as String?;
      return _ok(championshipId)
          ? '/app/championships/$championshipId'
          : '/app/championships';
    // ── Partidas ──────────────────────────────────────────────────────────

    case 'match_invite':
    case 'match_changed':
    case 'match_cancelled':
    case 'match_invite_reminder':
    case 'match_started':
    case 'teams_assigned':
    case 'match_ended':
    case 'match_no_quorum':
    case 'mvp_voting_reminder':
    case 'attendance_confirmed':
    case 'attendance_accepted':
    case 'attendance_rejected':
    case 'quorum_reached':
    case 'match_waiting_list':
    case 'match_waiting_promoted':
      if (_ok(matchId)) return '/app/matches?matchId=$matchId';
      return '/app/matches';

    // Convites/candidaturas de jogadores de fora não exigem que o usuário
    // pertença à patota. A tela de convidado resolve o acesso pelo matchId.
    case 'match_application_invite':
      if (_ok(matchId)) return '/app/guest-match/$matchId';
      return '/app/match-invitations';

    case 'match_application_closed':
    case 'match_application_rejected':
      return '/app/match-invitations';

    case 'match_application':
    case 'match_application_declined':
      return '/app/applicants';

    case 'match_finalized':
    case 'match_mvp':
      if (_ok(groupId) && _ok(matchId)) {
        return '/app/history/$groupId/$matchId';
      }
      return '/app/history';

    // ── Votações ──────────────────────────────────────────────────────────

    case 'poll_created':
    case 'poll_closed':
    case 'poll_reminder':
    case 'poll_deadline_changed':
      final pollId = data['pollId'] as String?;
      if (data['pollType'] == 'event') {
        return _ok(pollId)
            ? '/app/polls/events?pollId=$pollId'
            : '/app/polls/events';
      }
      return _ok(pollId)
          ? '/app/polls/votes?pollId=$pollId'
          : '/app/polls/votes';

    // ── Calendário ────────────────────────────────────────────────────────

    case 'event_created':
    case 'event_updated':
    case 'event_deleted':
    case 'event_reminder':
      return '/app/calendar';

    // ── Financeiro ────────────────────────────────────────────────────────

    case 'payment_pending':
    case 'payment_confirmed':
    case 'monthly_payment_reminder':
    case 'extra_charge_discount':
    case 'charge_fully_paid':
      return '/app/payments';

    case 'billing_reminder':
      return _ok(groupId) ? '/app/plano?groupId=$groupId' : '/app/plano';

    // ── Grupo / membros ───────────────────────────────────────────────────

    case 'group_join_request':
      return '/app/groups';
    case 'group_join_decision':
      return '/app/join-group';

    case 'group_invite':
    case 'group_invite_cancelled':
      return '/app/invites';

    case 'player_left':
    case 'player_removed':
    case 'player_removed_self':
    case 'promoted_admin':
    case 'promoted_financeiro':
    case 'admin_removed':
    case 'financeiro_removed':
    case 'group_invite_rejected':
    case 'invite_accepted':
      return '/app/groups';

    // ── Planilhas antigas (importação manual pela equipe) ─────────────────

    case 'group_spreadsheet':
      return _ok(groupId)
          ? '/app/spreadsheets?groupId=$groupId'
          : '/app/spreadsheets';

    // ── Temporadas ────────────────────────────────────────────────────────

    case 'season_closed':
      final seasonId = data['seasonId'] as String?;
      return _ok(seasonId) ? '/app/seasons/$seasonId' : '/app/conquistas';

    // ── Outros ────────────────────────────────────────────────────────────

    case 'birthday':
      return '/app/birthdays';

    case 'password_changed':
      return '/app/account';

    case 'admin_notification':
    case 'admin_broadcast':
    case 'content_report':
    case 'report_resolved':
    case 'crm_lead_assigned':
    case 'crm_lead_reminder':
    case 'generic':
      return '/app';

    default:
      return '/app';
  }
}

bool _ok(String? s) => s != null && s.isNotEmpty;
