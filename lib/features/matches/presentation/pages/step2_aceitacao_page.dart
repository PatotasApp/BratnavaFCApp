import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/api/api_constants.dart';
import '../../../../core/constants/feature_flags.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/presentation/widgets/avatar_widget.dart';
import '../../../../shared/presentation/widgets/group_icon_renderer.dart';
import '../../../../shared/presentation/widgets/prototype_ui.dart';
import '../../../../shared/presentation/widgets/user_profile_link.dart';
import '../../../../shared/presentation/widgets/participation_history_sheet.dart';
import '../../../auth/presentation/providers/account_store.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../discovery/data/discovery_datasource.dart';
import '../../../discovery/domain/discovery_models.dart';
import '../../../discovery/presentation/pages/discovery_search_page.dart';
import '../../../discovery/presentation/providers/applicants_menu_provider.dart';
import '../../../dashboard/presentation/providers/dashboard_provider.dart';
import '../../../group_settings/presentation/providers/group_settings_provider.dart';
import '../../../members/presentation/providers/members_provider.dart';
import '../../domain/entities/match_models.dart';
import '../providers/match_provider.dart';
import '../widgets/match_add_guest_sheet.dart';
import '../widgets/match_guest_options_sheet.dart';
import '../widgets/match_player_role_toggle.dart';

class Step2AceitacaoPage extends ConsumerStatefulWidget {
  final Widget? linkedPollStrip;
  const Step2AceitacaoPage({super.key, this.linkedPollStrip});

  @override
  ConsumerState<Step2AceitacaoPage> createState() => _Step2State();
}

class _Step2State extends ConsumerState<Step2AceitacaoPage> {
  Future<void> _inviteLinkedGuest(String groupId, String matchId) async {
    final dio = ref.read(dioProvider);
    try {
      final response = await dio.get(ApiConstants.groupById(groupId));
      final body = response.data as Map;
      final group = (body['data'] ?? body) as Map;
      final guests = ((group['players'] ?? []) as List)
          .whereType<Map>()
          .where((p) =>
              p['isGuest'] == true &&
              (p['userId'] == null || p['guestHasGroupAccess'] == true) &&
              p['status'] == 1)
          .toList();
      if (!mounted) return;
      await showModalBottomSheet<void>(
          context: context,
          useSafeArea: true,
          builder: (ctx) => Consumer(builder: (context, ref, _) {
                final state = ref.watch(matchNotifierProvider);
                final players = [
                  ...state.acceptedPlayers,
                  ...state.rejectedPlayers,
                  ...state.waitingPlayers,
                  ...state.pendingPlayers,
                ];
                return SafeArea(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const ListTile(title: Text('Convidados cadastrados')),
                  if (guests.isEmpty)
                    const ListTile(
                        title: Text('Nenhum convidado cadastrado disponível.')),
                  Flexible(
                      child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: guests.length,
                          itemBuilder: (ctx, i) {
                            final guest = guests[i];
                            final id = guest['id'].toString();
                            final matching =
                                players.where((p) => p.playerId == id);
                            final player =
                                matching.isEmpty ? null : matching.first;
                            final withoutAccount = guest['userId'] == null;
                            final alreadyIncluded = withoutAccount && player != null;
                            final invited = player?.hasMatchInvite == true;
                            final status = alreadyIncluded
                                ? 'Na partida'
                                : !invited
                                ? null
                                : switch (player!.inviteResponse) {
                                    InviteResponse.pending => 'Convite enviado',
                                    InviteResponse.accepted => 'Convite aceito',
                                    InviteResponse.declined =>
                                      'Convite recusado',
                                    InviteResponse.waiting =>
                                      'Na lista de espera',
                                  };
                            return ListTile(
                                title: Text(guest['name']?.toString() ?? ''),
                                subtitle: status == null ? null : Text(status),
                                trailing: TextButton(
                                    onPressed: alreadyIncluded ? null : () async {
                                      if (invited) {
                                        final confirmed =
                                            await showDialog<bool>(
                                          context: ctx,
                                          builder: (dialogContext) =>
                                              AlertDialog(
                                            title:
                                                const Text('Cancelar convite?'),
                                            content: const Text(
                                                'O convidado não poderá responder e, se estiver confirmado, sairá da partida.'),
                                            actions: [
                                              TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(
                                                          dialogContext, false),
                                                  child: const Text('Voltar')),
                                              TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(
                                                          dialogContext, true),
                                                  child: const Text(
                                                      'Cancelar convite')),
                                            ],
                                          ),
                                        );
                                        if (confirmed != true || !ctx.mounted) {
                                          return;
                                        }
                                      }
                                      try {
                                        final path =
                                            '/api/Matches/group/$groupId/$matchId/guests/$id/invite';
                                        if (invited) {
                                          await dio.delete(path);
                                        } else {
                                          await dio.post(path);
                                        }
                                        await ref
                                            .read(
                                                matchNotifierProvider.notifier)
                                            .refresh();
                                        if (ctx.mounted) {
                                          ScaffoldMessenger.of(ctx)
                                              .showSnackBar(SnackBar(
                                                  content: Text(invited
                                                      ? 'Convite cancelado.'
                                                      : withoutAccount
                                                          ? 'Convidado incluído na partida.'
                                                          : 'Convite enviado.')));
                                        }
                                      } catch (_) {
                                        if (ctx.mounted) {
                                          ScaffoldMessenger.of(ctx)
                                              .showSnackBar(const SnackBar(
                                                  content: Text(
                                                      'Não foi possível atualizar o convite.')));
                                        }
                                      }
                                    },
                                    child: Text(alreadyIncluded
                                        ? 'Na partida'
                                        : invited
                                        ? 'Cancelar convite'
                                        : 'Convidar')));
                          })),
                ]));
              }));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Não foi possível carregar os convidados.')));
      }
    }
  }

  static const _tabAccepted = 'Aceitos';
  static const _tabRejected = 'Não aceitos';
  static const _tabPending = 'Pendentes';
  static const _tabs = [_tabAccepted, _tabRejected, _tabPending];

  /// O protótipo separa as três respostas em abas, com uma lista só embaixo.
  /// Empilhar os três cards obrigava a rolar a tela inteira para chegar nos
  /// pendentes, que é justamente onde há trabalho a fazer.
  String _tab = _tabAccepted;

  Future<void> _showHistory(
      String groupId, String matchId, MatchPlayerInfo player) async {
    await showParticipationHistorySheet(
      context: context,
      playerName: player.playerName,
      history: ref
          .read(matchDsProvider)
          .fetchParticipationHistory(groupId, matchId, player.playerId),
    );
  }

  Future<void> _goNext() async {
    await ref.read(matchNotifierProvider.notifier).goToMatchmaking();
  }

  Future<void> _manageOpenings(String groupId, String matchId) async {
    final api = DiscoveryDataSource(ref.read(dioProvider));
    final messenger = ScaffoldMessenger.of(context);
    var profile = await api.group(groupId).catchError((Object e) {
      debugPrint('[Completar partida] falha ao carregar a patota: $e');
      messenger.showSnackBar(SnackBar(
          content: Text('Não foi possível carregar as vagas da partida. $e')));
      throw e;
    });
    DiscoveryMatch? current;
    for (final match in profile.matches) {
      if (match.id.toLowerCase() == matchId.toLowerCase()) {
        current = match;
        break;
      }
    }
    if (!mounted) return;
    if (current == null) {
      debugPrint('[Completar partida] partida $matchId não veio em '
          'upcomingMatches (${profile.matches.map((m) => m.id).toList()})');
      messenger.showSnackBar(const SnackBar(
          content: Text('Esta partida não está disponível para receber '
              'jogadores de fora (precisa estar em aceitação e ainda não ter '
              'começado).')));
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(builder: (ctx, setSheet) {
        Future<void> reload() async {
          profile = await api.group(groupId);
          for (final match in profile.matches) {
            if (match.id == matchId) {
              current = match;
              break;
            }
          }
          if (ctx.mounted) setSheet(() {});
        }

        Future<void> add() async {
          var slots = 1;
          var position = 1;
          final ok = await showDialog<bool>(
              context: ctx,
              builder: (dialogContext) => StatefulBuilder(
                  builder: (ctx, setDialog) => AlertDialog(
                        title: const Text('Abrir vagas'),
                        content:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          DropdownButtonFormField<int>(
                              initialValue: position,
                              decoration: const InputDecoration(
                                  labelText: 'Preferência'),
                              items: const [
                                DropdownMenuItem(
                                    value: 1, child: Text('Qualquer posição')),
                                DropdownMenuItem(
                                    value: 2, child: Text('Linha')),
                                DropdownMenuItem(
                                    value: 3, child: Text('Goleiro')),
                              ],
                              onChanged: (v) =>
                                  setDialog(() => position = v ?? 1)),
                          const SizedBox(height: 12),
                          TextFormField(
                              initialValue: '1',
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                  labelText: 'Quantidade'),
                              onChanged: (v) => slots = int.tryParse(v) ?? 1),
                        ]),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Cancelar')),
                          FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Publicar'))
                        ],
                      )));
          if (ok == true) {
            await api.createOpening(groupId, matchId, slots, position);
            await reload();
          }
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('Completar a partida',
                            style: Theme.of(ctx)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w900)),
                        const Text(
                            'Publique vagas ou convide um perfil específico.')
                      ])),
                  IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded))
                ]),
                const SizedBox(height: 16),
                if (current!.openings.isEmpty)
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text('Nenhuma vaga aberta nesta partida.',
                          textAlign: TextAlign.center)),
                ...current!.openings.map((opening) => Card(
                    child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          Icon(opening.position == 3
                              ? Icons.sports_soccer_rounded
                              : Icons.directions_run_rounded),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Text(
                                  '${opening.label}\n${opening.available} ${opening.available == 1 ? 'vaga disponível' : 'vagas disponíveis'}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700))),
                          IconButton.filledTonal(
                              tooltip: 'Buscar jogador',
                              onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                      builder: (_) => Scaffold(
                                          appBar: AppBar(
                                              title:
                                                  const Text('Buscar jogador')),
                                          body: DiscoverySearchPage(
                                              preferredMatchId: matchId,
                                              openingId: opening.id)))),
                              icon: const Icon(Icons.person_search_rounded)),
                          IconButton(
                              tooltip: 'Excluir vaga',
                              onPressed: () async {
                                await api.deleteOpening(groupId, opening.id);
                                await reload();
                              },
                              icon: Icon(Icons.delete_outline_rounded,
                                  color: Theme.of(ctx).colorScheme.error)),
                        ])))),
                const SizedBox(height: 12),
                FilledButton.icon(
                    onPressed: add,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Abrir nova vaga')),
              ]),
        );
      }),
    );
  }

  Future<void> _addGuest(GroupIcons icons) async {
    final added = await showMatchAddGuestSheet(
      context: context,
      icons: icons,
      onSubmit: (name, isGoalkeeper, starRating) => ref
          .read(matchNotifierProvider.notifier)
          .addGuest(name, isGoalkeeper, starRating),
    );
    if (added == true && mounted) {
      setState(() => _tab = _tabAccepted);
    }
  }

  Future<void> _showGuestOptions(
      String groupId, String? matchId, GroupIcons icons) async {
    final choice = await showModalBottomSheet<MatchGuestChoice>(
      context: context,
      showDragHandle: true,
      builder: (context) => MatchGuestOptionsSheet(
        canChooseExisting: (matchId?.isNotEmpty ?? false) && groupId.isNotEmpty,
      ),
    );
    if (!mounted) return;
    if (choice == MatchGuestChoice.existing &&
        matchId != null &&
        matchId.isNotEmpty) {
      await _inviteLinkedGuest(groupId, matchId);
    } else if (choice == MatchGuestChoice.newGuest) {
      await _addGuest(icons);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(matchNotifierProvider.select((state) => state.error),
        (previous, error) {
      if (error == null || error == previous) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
      ref.read(matchNotifierProvider.notifier).clearError();
    });
    final s = ref.watch(matchNotifierProvider);
    final account = ref.watch(accountStoreProvider).activeAccount;
    final activePlayer = ref.watch(activePlayerProvider);
    final myProfile = ref.watch(myProfileProvider).valueOrNull;
    final activePlayerPhoto = activePlayer?.photoUrl?.trim();
    final myPhotoUrl = activePlayerPhoto?.isNotEmpty == true
        ? activePlayerPhoto
        : myProfile?.photoUrl;
    final accepted = s.acceptedPlayers;
    final rejected = s.rejectedPlayers;
    final pending = s.pendingPlayers;
    final waiting = s.waitingPlayers;
    final myId = account?.activePlayerId ?? activePlayer?.playerId ?? '';
    // O jogador manda no grupo: `activeGroupId` da conta pode apontar
    // para uma patota sem jogador nosso, e aí toda rota por grupo
    // responde 403. Ver dashboard_page para o diagnóstico completo.
    final gid = account?.activeGroupId ?? activePlayer?.groupId ?? '';
    final isGroupAdmin =
        gid.isNotEmpty && (account?.isGroupAdmin(gid) ?? false);
    final isAdmin = isGroupAdmin;
    final icons =
        GroupIcons.from(ref.watch(groupSettingsProvider(gid)).valueOrNull);

    return Column(
      children: [
        // ── Barra de progresso ───────────────────────────────────────────
        // ── Cards de aceitação ───────────────────────────────────────────
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.read(matchNotifierProvider.notifier).refresh(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _AcceptanceSummaryCard(
                    playedAt: s.playedAt,
                    placeName: s.placeName,
                    acceptedCount: accepted.length,
                    maxPlayers: s.maxPlayers,
                    pendingCount: pending.length,
                    waitingCount: waiting.length,
                  ),
                  if (FeatureFlags.externalPlayerInteractionsEnabled &&
                      isAdmin &&
                      (s.matchId ?? '').isNotEmpty &&
                      gid.isNotEmpty &&
                      (ref
                              .watch(groupOpenToOutsidersProvider(gid))
                              .valueOrNull ??
                          false)) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: () => _manageOpenings(gid, s.matchId!),
                          icon: const Icon(Icons.person_add_alt_1_rounded),
                          label: const Text('Completar com jogadores de fora'),
                        )),
                  ],
                  if (widget.linkedPollStrip != null) ...[
                    const SizedBox(height: 10),
                    widget.linkedPollStrip!,
                  ],
                  if (isAdmin) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const Key('call-match-guests-button'),
                        onPressed: s.mutating
                            ? null
                            : () => _showGuestOptions(gid, s.matchId, icons),
                        icon: const Icon(Icons.person_add_alt_1_outlined,
                            size: 17),
                        label: const Text('Chamar convidados'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  PrototypeSegmented(
                    items: _tabs,
                    value: _tab,
                    semanticLabel: 'Filtrar por resposta',
                    labelBuilder: (tab) => switch (tab) {
                      _tabRejected => '$tab · ${rejected.length}',
                      _tabPending => '$tab · ${pending.length}',
                      _ => '$tab · ${accepted.length}',
                    },
                    onChanged: (t) => setState(() => _tab = t),
                  ),
                  const SizedBox(height: 12),
                  _InviteCard(
                    title: _tab,
                    count: switch (_tab) {
                      _tabRejected => rejected.length,
                      _tabPending => pending.length,
                      _ => accepted.length,
                    },
                    items: switch (_tab) {
                      _tabRejected => rejected,
                      _tabPending => pending,
                      _ => accepted,
                    },
                    variant: switch (_tab) {
                      _tabRejected => _InviteVariant.rejected,
                      _tabPending => _InviteVariant.pending,
                      _ => _InviteVariant.accepted,
                    },
                    waitingItems: _tab == _tabAccepted ? waiting : const [],
                    myId: myId,
                    myPhotoUrl: myPhotoUrl,
                    isAdmin: isAdmin,
                    icons: icons,
                    pendingPlayerIds: s.pendingPlayerIds,
                    onAccept: (pid) => ref
                        .read(matchNotifierProvider.notifier)
                        .acceptInvite(pid),
                    onReject: (pid) => ref
                        .read(matchNotifierProvider.notifier)
                        .rejectInvite(pid),
                    onSetRole: (mpId, gk) => ref
                        .read(matchNotifierProvider.notifier)
                        .setPlayerRole(mpId, gk),
                    onHistory: isAdmin && (s.matchId ?? '').isNotEmpty
                        ? (player) => _showHistory(gid, s.matchId!, player)
                        : null,
                  ),
                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
        ),

        // ── Botão Ir para MatchMaking (admin do grupo) ───────────────────
        if (isGroupAdmin)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: (s.mutating || !s.canAdvanceToMatchmaking)
                      ? null
                      : _goNext,
                  icon: s.mutating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.onDark))
                      : const Icon(Icons.arrow_forward),
                  label: const Text('Ir para montagem dos times'),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ── Variante do card ──────────────────────────────────────────────────────────

class _AcceptanceSummaryCard extends StatelessWidget {
  final DateTime? playedAt;
  final String? placeName;
  final int acceptedCount;
  final int maxPlayers;
  final int pendingCount;
  final int waitingCount;

  const _AcceptanceSummaryCard({
    required this.playedAt,
    required this.placeName,
    required this.acceptedCount,
    required this.maxPlayers,
    required this.pendingCount,
    required this.waitingCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = AppColors.accentOf(theme.brightness);

    final dateText = playedAt == null
        ? null
        : DateFormat("EEEE, dd/MM/yyyy", "pt_BR").format(playedAt!);
    final place = placeName?.trim();
    final meta = [
      if (dateText != null) dateText[0].toUpperCase() + dateText.substring(1),
      if (place != null && place.isNotEmpty) place,
    ].join(' \u00b7 ');

    // Espelha `.proto-acceptance-summary`: borda esquerda de 3px no accent,
    // \u00edcone circular de 40px e a contagem em destaque (17px). A vers\u00e3o anterior
    // usava azul \u2014 cor que n\u00e3o existe na paleta do prot\u00f3tipo \u2014 e escondia o
    // n\u00famero num canto, atr\u00e1s de uma barra de porcentagem.
    final borderColor = isDark ? AppColors.darkElevated : AppColors.lightBorder;

    // A faixa lateral do accent é desenhada como filha, não como
    // `Border(left: ... width: 3)`. Um `Border` não-uniforme junto de
    // `borderRadius` é proibido pelo Flutter ("A borderRadius can only be
    // given for a uniform Border"): o BoxDecoration falha ao pintar e o card
    // inteiro sai vazio — sem ícone, sem texto, sem borda. Era esse o card em
    // branco na tela, não dado faltando.
    return Container(
      constraints: const BoxConstraints(minHeight: 76),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSubtle : AppColors.lightCard,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: borderColor),
        boxShadow: isDark
            ? null
            : [
                const BoxShadow(
                  color: AppColors.shadow08,
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            // Faixa do accent: `Positioned` com top/bottom esticando na
            // altura que o conteúdo definir. `Row` com stretch não serviria
            // aqui — a altura chega sem limite, vindo de um scroll.
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 3,
              child: ColoredBox(color: accent),
            ),
            Padding(
              // 14 do protótipo + 3 da faixa.
              padding: const EdgeInsets.fromLTRB(17, 12, 14, 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.accentBgOf(theme.brightness),
                    ),
                    child: Icon(Icons.groups_rounded,
                        size: 20,
                        color: AppColors.accentTextOf(theme.brightness)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          maxPlayers > 0
                              ? "$acceptedCount / $maxPlayers confirmados"
                              : "$acceptedCount confirmados",
                          style: TextStyle(
                            fontSize: 17,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            color:
                                isDark ? AppColors.onDark : AppColors.lightText,
                          ),
                        ),
                        if (meta.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
                            ),
                          ),
                        ],
                        if (pendingCount > 0) ...[
                          const SizedBox(height: 3),
                          Text(
                            "$pendingCount aguardando resposta",
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
                            ),
                          ),
                        ],
                        if (waitingCount > 0) ...[
                          const SizedBox(height: 3),
                          Text('$waitingCount na lista de espera',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: isDark
                                      ? AppColors.amber400
                                      : AppColors.amber800,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _InviteVariant { accepted, rejected, pending, waiting }

/// Restaram só as duas regras de comportamento. Os seis getters de cor
/// (`topBorder`, `headerColor`, `countBg`, `countFg`, `avatarBg`, `avatarFg`)
/// saíram junto com a repaginação: no protótipo a resposta não pinta card,
/// cabeçalho nem avatar — quem indica o filtro é a aba selecionada.
extension _InviteVariantX on _InviteVariant {
  bool get showAcceptBtn {
    return this == _InviteVariant.pending || this == _InviteVariant.rejected;
  }

  bool get showRejectBtn {
    return this == _InviteVariant.pending ||
        this == _InviteVariant.accepted ||
        this == _InviteVariant.waiting;
  }
}

// ── Card de convite pessoal (para quem é admin e também jogador) ──────────────

class _InviteCard extends StatelessWidget {
  final String title;
  final int count;
  final List<MatchPlayerInfo> items;
  final List<MatchPlayerInfo> waitingItems;
  final _InviteVariant variant;
  final String myId;
  final String? myPhotoUrl;
  final bool isAdmin;
  final GroupIcons icons;

  /// playerIds com aceite/recusa em voo. Antes isto era um `bool mutating`
  /// único, que desabilitava a tela inteira a cada toque.
  final Set<String> pendingPlayerIds;

  final void Function(String pid) onAccept;
  final void Function(String pid) onReject;
  final void Function(String mpId, bool isGk) onSetRole;
  final void Function(MatchPlayerInfo player)? onHistory;

  const _InviteCard({
    required this.title,
    required this.count,
    required this.items,
    this.waitingItems = const [],
    required this.variant,
    required this.myId,
    this.myPhotoUrl,
    required this.isAdmin,
    this.icons = GroupIcons.defaults,
    required this.pendingPlayerIds,
    required this.onAccept,
    required this.onReject,
    required this.onSetRole,
    this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final regular = items.where((p) => !p.isGuest).toList();
    final guests = items.where((p) => p.isGuest).toList();
    // Sort: current user first
    regular.sort((a, b) {
      if (a.playerId == myId) return -1;
      if (b.playerId == myId) return 1;
      return 0;
    });

    // `.proto-card`: raio 16, padding 14, borda neutra — sem barra colorida no
    // topo e sem cabeçalho tingido pela variante. No protótipo a cor da
    // resposta não pinta o card; quem diferencia é a aba selecionada.
    return Container(
      padding: const EdgeInsets.all(PrototypeLayout.cardPadding),
      decoration: BoxDecoration(
        color: isDark ? AppColors.slate900 : AppColors.lightCard,
        border: Border.all(
            color: isDark ? AppColors.slate700 : AppColors.lightBorder),
        borderRadius: BorderRadius.circular(PrototypeLayout.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // `SectionTitle`: título em caixa normal + contagem num chip neutro.
          PrototypeSectionTitle(title: title, count: '$count'),
          const SizedBox(height: 10),
          Column(
            children: [
              if (regular.isEmpty && guests.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Column(
                    children: [
                      Icon(Icons.group_outlined,
                          size: 20, color: AppColors.slate400),
                      SizedBox(height: 6),
                      Text('Nenhum jogador',
                          style: TextStyle(
                              fontSize: 12, color: AppColors.slate400)),
                    ],
                  ),
                )
              else ...[
                ..._withDividers(
                  regular.map(_row).toList(),
                  isDark: isDark,
                ),
                if (guests.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          'CONVIDADOS',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.6,
                            color: isDark
                                ? AppColors.slate500
                                : AppColors.slate400,
                          ),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ]),
                  ),
                  ..._withDividers(
                    guests.map(_row).toList(),
                    isDark: isDark,
                  ),
                ],
              ],
              if (waitingItems.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Divider(
                          color: isDark
                              ? AppColors.slate700
                              : AppColors.lightBorder,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'LISTA DE ESPERA',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: isDark
                                ? AppColors.amber400
                                : AppColors.amber800,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color:
                              isDark ? AppColors.amber950 : AppColors.amber50,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${waitingItems.length}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.amber200
                                : AppColors.amber800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ..._withDividers(
                  waitingItems
                      .map((player) =>
                          _row(player, rowVariant: _InviteVariant.waiting))
                      .toList(),
                  isDark: isDark,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(MatchPlayerInfo p, {_InviteVariant? rowVariant}) => _PlayerRow(
        player: p,
        isMe: p.playerId == myId,
        photoUrlOverride: p.playerId == myId ? myPhotoUrl : null,
        isGuest: p.isGuest,
        isAdmin: isAdmin,
        icons: icons,
        variant: rowVariant ?? variant,
        // São duas ações independentes na mesma linha. O aceite/recusa usa o
        // playerId; a troca de função usa o matchPlayerId. Não compartilhe o
        // indicador visual entre elas.
        inviteBusy: pendingPlayerIds.contains(p.playerId),
        roleBusy: pendingPlayerIds.contains(p.matchPlayerId),
        onAccept: onAccept,
        onReject: onReject,
        onSetRole: onSetRole,
        onHistory: onHistory,
      );

  /// `.proto-card>.proto-list-row+.proto-list-row{border-top-color:…}` — o
  /// protótipo separa as linhas de dentro de um card por um fio, não por
  /// espaçamento com cada linha virando um cartão próprio.
  static List<Widget> _withDividers(List<Widget> rows, {required bool isDark}) {
    final out = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) {
        out.add(Divider(
          height: 1,
          thickness: 1,
          color: isDark ? AppColors.slate800 : AppColors.lightBorder,
        ));
      }
      out.add(rows[i]);
    }
    return out;
  }
}

// ── Linha de jogador ──────────────────────────────────────────────────────────

class _PlayerRow extends StatelessWidget {
  static const double _avatarSize = 44;
  static const double _identityLineHeight = 18;
  static const double _metadataLineHeight = 24;
  static const double _actionsGap = 6;
  static const double _actionsWidth =
      PrototypeLayout.minimumTouchTarget * 2 + _actionsGap;

  final MatchPlayerInfo player;
  final bool isMe;
  final String? photoUrlOverride;
  final bool isGuest;
  final bool isAdmin;
  final GroupIcons icons;
  final _InviteVariant variant;

  /// Aceite/recusa e troca de função podem acontecer na mesma linha, mas são
  /// operações distintas e precisam de indicadores de carregamento próprios.
  final bool inviteBusy;
  final bool roleBusy;

  final void Function(String) onAccept;
  final void Function(String) onReject;
  final void Function(String, bool) onSetRole;
  final void Function(MatchPlayerInfo player)? onHistory;

  const _PlayerRow({
    required this.player,
    required this.isMe,
    this.photoUrlOverride,
    required this.isGuest,
    required this.isAdmin,
    this.icons = GroupIcons.defaults,
    required this.variant,
    required this.inviteBusy,
    required this.roleBusy,
    required this.onAccept,
    required this.onReject,
    required this.onSetRole,
    this.onHistory,
  });

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return (parts[0][0] + parts.last[0]).toUpperCase();
  }

  // O administrador pode responder por qualquer jogador; o convidado precisa
  // ter sido chamado antes de responder por conta própria.
  bool get _canAct => (isAdmin && !(isMe && isGuest)) ||
      (isMe && (!isGuest || player.hasMatchInvite));

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);

    // `.proto-avatar`: quadrado arredondado de 34 com raio 12, em accent-bg
    // sobre accent-text — não um círculo colorido pela resposta. No protótipo
    // o avatar não muda de cor conforme aceito/recusado/pendente.
    final avatarBg = isGuest
        ? (isDark
            ? AppColors.amber500.withValues(alpha: 0.3)
            : AppColors.amber200)
        : AppColors.accentBgOf(theme.brightness);
    final avatarFg = isGuest
        ? AppColors.warningLight
        : AppColors.accentTextOf(theme.brightness);

    final showAccept = _canAct && variant.showAcceptBtn;
    final showReject = _canAct && variant.showRejectBtn;
    final hasActions = showAccept || showReject;
    Widget selfBadge() => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.accentOf(theme.brightness),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            'Você',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              height: 1.2,
              color: AppColors.onAccentOf(theme.brightness),
            ),
          ),
        );
    final photoUrl = player.photoUrl?.trim().isNotEmpty == true
        ? player.photoUrl
        : photoUrlOverride;
    final hasPhoto = photoUrl?.trim().isNotEmpty == true;

    // `.proto-card>.proto-list-row`: fundo e borda transparentes. A linha só
    // vira um cartão próprio quando está solta fora de um card.
    return Container(
      constraints:
          const BoxConstraints(minHeight: PrototypeLayout.listRowMinHeight),
      padding: PrototypeLayout.listRowPadding,
      child: Row(
        children: [
          UserProfileLink(
            userId: player.userId,
            child: (!isGuest || hasPhoto)
                ? AvatarWidget(
                    name: player.playerName,
                    photoUrl: photoUrl,
                    size: _avatarSize,
                    fit: BoxFit.cover,
                  )
                : Container(
                    width: _avatarSize,
                    height: _avatarSize,
                    decoration: BoxDecoration(
                      color: avatarBg,
                      borderRadius:
                          BorderRadius.circular(PrototypeLayout.avatarRadius),
                    ),
                    child: Center(
                      child: Text(
                        _initials(player.playerName),
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: avatarFg),
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: PrototypeLayout.rowGap),

          // Template fixo de identidade: o nome sempre ocupa a primeira
          // faixa; função e badges sempre ocupam a segunda. Assim nomes
          // curtos, longos e convidados não deslocam os demais controles.
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  key: ValueKey('match-player-name-${player.matchPlayerId}'),
                  height: _identityLineHeight,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Row(children: [
                      Expanded(
                          child: UserProfileLink(
                              userId: player.userId,
                              child: Text(player.playerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? AppColors.onDark
                                          : AppColors.lightText)))),
                      if (onHistory != null)
                        IconButton(
                          key: ValueKey(
                              'match-player-history-${player.playerId}'),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                              width: 32, height: 32),
                          tooltip: 'Ver histórico de ações',
                          onPressed: () => onHistory!(player),
                          icon:
                              const Icon(Icons.info_outline_rounded, size: 18),
                        ),
                    ]),
                  ),
                ),
                const SizedBox(height: 2),
                SizedBox(
                  key:
                      ValueKey('match-player-metadata-${player.matchPlayerId}'),
                  height: _metadataLineHeight,
                  child: Row(
                    children: [
                      if (isAdmin)
                        MatchPlayerRoleToggle(
                          playerName: player.playerName,
                          isGoalkeeper: player.isGoalkeeper,
                          icons: icons,
                          busy: roleBusy,
                          onPressed: () => onSetRole(
                              player.matchPlayerId, !player.isGoalkeeper),
                        )
                      else
                        SizedBox(
                          width: 74,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: renderGroupIcon(
                              player.isGoalkeeper
                                  ? icons.goalkeeper
                                  : icons.player,
                              size: 14,
                              color: AppColors.slate400,
                            ),
                          ),
                        ),
                      if (isMe && hasActions) ...[
                        const SizedBox(width: 5),
                        selfBadge(),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: PrototypeLayout.rowGap),

          // Com duas ações, recusar fica à esquerda e aceitar à direita. Se só
          // houver uma ação, ela ocupa a coluna da direita.
          SizedBox(
            key: ValueKey('match-player-actions-${player.matchPlayerId}'),
            width: _actionsWidth,
            child: !hasActions && isMe
                ? Align(alignment: Alignment.centerRight, child: selfBadge())
                : Row(
                    children: [
                      SizedBox(
                        width: PrototypeLayout.minimumTouchTarget,
                        child: showReject && showAccept
                            ? _ActionBtn(
                                icon: Icons.close,
                                isDark: isDark,
                                tooltip: 'Recusar',
                                enabled: !inviteBusy,
                                onTap: () => onReject(player.playerId),
                              )
                            : null,
                      ),
                      const SizedBox(width: _actionsGap),
                      SizedBox(
                        width: PrototypeLayout.minimumTouchTarget,
                        child: showAccept
                            ? _ActionBtn(
                                icon: Icons.check,
                                isDark: isDark,
                                tooltip: 'Aceitar',
                                enabled: !inviteBusy,
                                onTap: () => onAccept(player.playerId),
                              )
                            : showReject
                                ? _ActionBtn(
                                    icon: Icons.close,
                                    isDark: isDark,
                                    tooltip: 'Recusar',
                                    enabled: !inviteBusy,
                                    onTap: () => onReject(player.playerId),
                                  )
                                : null,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// `.proto-icon-btn`: 44×44, raio 12, borda de card sobre fundo de card e
/// ícone de 15 em text-secondary. Antes eram quadrados de 28 tingidos de verde
/// ou vermelho — fora da paleta e abaixo do alvo de toque mínimo do protótipo.
class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final bool isDark;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  const _ActionBtn({
    required this.icon,
    required this.isDark,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          enabled: enabled,
          label: tooltip,
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(PrototypeLayout.controlRadius),
            child: Opacity(
              opacity: enabled ? 1.0 : 0.4,
              child: Container(
                width: PrototypeLayout.minimumTouchTarget,
                height: PrototypeLayout.minimumTouchTarget,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.slate900 : AppColors.lightCard,
                  borderRadius:
                      BorderRadius.circular(PrototypeLayout.controlRadius),
                  border: Border.all(
                      color:
                          isDark ? AppColors.slate700 : AppColors.lightBorder),
                ),
                child: Icon(
                  icon,
                  size: 15,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
            ),
          ),
        ),
      );
}
