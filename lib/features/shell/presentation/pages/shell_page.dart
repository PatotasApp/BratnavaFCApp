import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/feature_flags.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/presentation/widgets/prototype_ui.dart';
import '../../../auth/presentation/providers/account_store.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/widgets/email_verification_banner.dart';
import '../../../dashboard/presentation/providers/dashboard_provider.dart';
import '../../../discovery/presentation/providers/applicants_menu_provider.dart';
import '../../../group_settings/presentation/providers/group_settings_provider.dart';
import '../../../replays/presentation/providers/replay_access_provider.dart';
import '../../../notifications/presentation/providers/notifications_provider.dart';
import '../../../groups/presentation/providers/group_invites_provider.dart';
import '../../../groups/presentation/providers/ratings_alert_provider.dart';
import '../../../retrospective/presentation/providers/retrospective_provider.dart';
import '../../../conquistas/presentation/providers/conquistas_provider.dart';
import '../../domain/shell_navigation_policy.dart';
import '../widgets/app_top_bar.dart';

class ShellPage extends ConsumerStatefulWidget {
  final Widget child;

  const ShellPage({super.key, required this.child});

  @override
  ConsumerState<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends ConsumerState<ShellPage>
    with WidgetsBindingObserver {
  static const _tabs = [
    _TabItem(
        icon: Icons.home_outlined,
        activeIcon: Icons.home,
        label: 'Visão geral',
        path: '/app'),
    _TabItem(
        icon: Icons.sports_soccer_outlined,
        activeIcon: Icons.sports_soccer,
        label: 'Partidas',
        path: '/app/matches'),
    _TabItem(
        icon: Icons.search_outlined,
        activeIcon: Icons.search,
        label: 'Buscar',
        path: '/app/search'),
    _TabItem(
        icon: Icons.history_outlined,
        activeIcon: Icons.history,
        label: 'Histórico',
        path: '/app/history'),
    _TabItem(
        icon: Icons.more_horiz_outlined,
        activeIcon: Icons.more_horiz,
        label: 'Mais',
        path: ''),
  ];

  static const _guestTabs = [
    _TabItem(
      icon: Icons.sports_soccer_outlined,
      activeIcon: Icons.sports_soccer,
      label: 'Convites para jogar',
      path: '/app/match-invitations',
    ),
    _TabItem(
      icon: Icons.account_circle_outlined,
      activeIcon: Icons.account_circle,
      label: 'Minha conta',
      path: '/app/account',
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Atualiza roles e grupos no startup para refletir promoções/convites externos.
    Future.microtask(
      () => ref.read(authNotifierProvider.notifier).refreshGroupMembership(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Future.microtask(_handleResume);
    }
  }

  Future<void> _handleResume() async {
    await ref.read(accountStoreProvider.notifier).reloadFromStorage();
    if (!mounted) return;
    await ref.read(authNotifierProvider.notifier).refreshGroupMembership();
    ref.invalidate(myNotificationsProvider);
    ref.invalidate(notifUnreadCountProvider);
    ref.invalidate(myGroupInvitesProvider);
    ref.invalidate(myGroupInviteCountProvider);
    ref.invalidate(retrospectiveGroupsProvider);
    ref.invalidate(conquistasGroupsProvider);
    final groupId = ref.read(accountStoreProvider).activeAccount?.activeGroupId;
    if (groupId != null && groupId.isNotEmpty) {
      ref.invalidate(retrospectiveAccessProvider(groupId));
    }
  }

  int _selectedIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    return shellNavigationIndexForPath(location);
  }

  @override
  Widget build(BuildContext context) {
    // O refresh de token deixou de existir aqui: o SDK do Firebase renova o ID
    // token sozinho, e o interceptor pega o token válido a cada request.

    final location = GoRouterState.of(context).uri.path;
    final account = ref.watch(accountStoreProvider).activeAccount;
    final guestOnly = account?.isGuestOnly ?? false;
    final homePath = guestOnly ? '/app/match-invitations' : '/app';
    final guestHasRetrospective = guestOnly &&
        (ref.watch(retrospectiveGroupsProvider).valueOrNull?.isNotEmpty ??
            false);
    final guestHasConquistas = guestOnly &&
        (ref.watch(conquistasGroupsProvider).valueOrNull?.isNotEmpty ?? false);
    final tabs = guestOnly
        ? [
            _guestTabs[0],
            if (guestHasConquistas)
              const _TabItem(
                  icon: Icons.emoji_events_outlined,
                  activeIcon: Icons.emoji_events,
                  label: 'Conquistas',
                  path: '/app/conquistas'),
            if (guestHasRetrospective)
              const _TabItem(
                  icon: Icons.auto_awesome_outlined,
                  activeIcon: Icons.auto_awesome,
                  label: 'Retrospectiva',
                  path: '/app/retrospectiva',
                  isNew: true),
            _guestTabs[1],
          ]
        : _tabs;
    final selected = guestOnly
        ? (location == '/app/account' || location == '/app/theme'
            ? tabs.length - 1
            : location == '/app/conquistas' && guestHasConquistas
                ? 1
                : location == '/app/retrospectiva' && guestHasRetrospective
                    ? (guestHasConquistas ? 2 : 1)
                    : 0)
        : _selectedIndex(context);
    // Key forces full widget subtree recreation on account switch, clearing
    // any widget-local state (timers, refresh flags) from the previous account.
    final accountKey = ref.watch(
      accountStoreProvider.select((s) => s.account?.userId),
    );

    // O back nativo do Android saía do app porque todas as telas navegam com
    // `context.go` (substitui a pilha, então o navigator não tem o que "pop").
    // Aqui: telas empilhadas (push) voltam normalmente; telas de aba voltam ao
    // Dashboard; só no Dashboard o back encerra o app.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final router = GoRouter.of(context);
        if (router.canPop()) {
          router.pop();
        } else if (location != homePath) {
          context.go(homePath);
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        appBar: const AppTopBar(),
        body: Column(
          children: [
            // Fica acima de tudo e some sozinho quando o e-mail é verificado.
            // Não bloqueia navegação: verificar é recomendado, não exigido.
            const EmailVerificationBanner(),
            Expanded(
              child: KeyedSubtree(
                key: ValueKey(accountKey),
                child: widget.child,
              ),
            ),
          ],
        ),
        bottomNavigationBar: _PrototypeBottomNavigation(
          tabs: tabs,
          selectedIndex: selected,
          onDestinationSelected: (i) {
            if (tabs[i].path.isNotEmpty) {
              context.go(tabs[i].path);
            } else {
              _openDrawer(context);
            }
          },
        ),
      ),
    );
  }

  void _openDrawer(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _MoreSheet(),
    );
  }
}

class _TabItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final String path;
  final bool isNew;

  const _TabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.path,
    this.isNew = false,
  });
}

class _PrototypeBottomNavigation extends StatelessWidget {
  final List<_TabItem> tabs;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  const _PrototypeBottomNavigation({
    required this.tabs,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: .96),
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: PrototypeLayout.bottomNavigationHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: List.generate(tabs.length, (index) {
                final item = tabs[index];
                final selected = selectedIndex == index;

                return Expanded(
                  child: Semantics(
                    selected: selected,
                    button: true,
                    label: item.label,
                    child: InkResponse(
                      radius: 34,
                      onTap: () => onDestinationSelected(index),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: PrototypeLayout.minimumTouchTarget,
                          minHeight: PrototypeLayout.minimumTouchTarget,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? theme.colorScheme.primaryContainer
                                    : AppColors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Stack(clipBehavior: Clip.none, children: [
                                Icon(selected ? item.activeIcon : item.icon,
                                    size: 19,
                                    color: selected
                                        ? theme.colorScheme.onPrimaryContainer
                                        : theme.colorScheme.onSurfaceVariant),
                                if (item.isNew)
                                  Positioned(
                                      right: -18,
                                      top: -5,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 3, vertical: 1),
                                        decoration: BoxDecoration(
                                            color: theme.colorScheme.primary,
                                            borderRadius:
                                                BorderRadius.circular(5)),
                                        child: Text('Novo',
                                            style: TextStyle(
                                                fontSize: 7,
                                                fontWeight: FontWeight.bold,
                                                color: theme
                                                    .colorScheme.onPrimary)),
                                      )),
                              ]),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 10,
                                color: selected
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurfaceVariant,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoreSheet extends ConsumerWidget {
  const _MoreSheet();

  static const _groups = [
    _MoreGroup(
      label: 'Desempenho',
      items: [
        _MoreItem(
          icon: Icons.bar_chart_outlined,
          label: 'Estatísticas',
          path: '/app/visual-stats',
          statsPermission: true,
        ),
        _MoreItem(
          icon: Icons.timeline_outlined,
          label: 'Meu Histórico',
          path: '/app/player-history',
        ),
        _MoreItem(
          icon: Icons.emoji_events_outlined,
          label: 'Conquistas',
          path: '/app/conquistas',
        ),
      ],
    ),
    // Ferramentas do evento de encerramento (só admin da patota).
    _MoreGroup(
      label: 'Evento',
      items: [
        _MoreItem(
          icon: Icons.auto_awesome_outlined,
          label: 'Retrospectiva',
          path: '/app/retrospectiva',
        ),
        _MoreItem(
          icon: Icons.people_alt_outlined,
          label: 'Monte seu Time',
          path: '/app/team-builder',
        ),
      ],
    ),
    _MoreGroup(
      label: 'Organização',
      items: [
        _MoreItem(
          icon: Icons.emoji_events_outlined,
          label: 'Campeonatos',
          path: '/app/championships',
        ),
        _MoreItem(
          icon: Icons.calendar_month_outlined,
          label: 'Calendário',
          path: '/app/calendar',
        ),
        _MoreItem(
          icon: Icons.event_busy_outlined,
          label: 'Ausências',
          path: '/app/absences',
        ),
        _MoreItem(
          icon: Icons.cake_outlined,
          label: 'Aniversários',
          path: '/app/birthdays',
        ),
        _MoreItem(
          icon: Icons.palette_outlined,
          label: 'Uniformes',
          path: '/app/team-colors',
        ),
      ],
    ),
    _MoreGroup(
      label: 'Social',
      items: [
        _MoreItem(
          icon: Icons.calendar_today_outlined,
          label: 'Eventos',
          path: '/app/polls/events',
        ),
        _MoreItem(
          icon: Icons.how_to_vote_outlined,
          label: 'Votações',
          path: '/app/polls/votes',
        ),
        _MoreItem(
          icon: Icons.video_library_outlined,
          label: 'Replays',
          path: '/app/replays',
        ),
      ],
    ),
    _MoreGroup(
      label: 'Gestão',
      items: [
        _MoreItem(
          icon: Icons.groups_outlined,
          label: 'Minha patota',
          path: '/app/groups',
        ),
        _MoreItem(
          icon: Icons.person_search_outlined,
          label: 'Interessados',
          path: '/app/applicants',
        ),
        _MoreItem(
          icon: Icons.payments_outlined,
          label: 'Pagamentos',
          path: '/app/payments',
        ),
        _MoreItem(
          icon: Icons.settings_outlined,
          label: 'Configurações',
          path: '/app/settings',
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final account = ref.watch(accountStoreProvider).activeAccount;
    final activePlayer = ref.watch(activePlayerProvider);
    final groupName = activePlayer?.groupName.trim();
    final moreTitle = groupName != null && groupName.isNotEmpty
        ? 'Mais ações de $groupName'
        : 'Mais ações da patota';
    // O jogador manda no grupo: `activeGroupId` da conta pode apontar
    // para uma patota sem jogador nosso, e aí toda rota por grupo
    // responde 403. Ver dashboard_page para o diagnóstico completo.
    final groupId = account?.activeGroupId ?? activePlayer?.groupId;
    final canSeeReplays = ref.watch(activeGroupReplayUiProvider);
    final canSeeRetrospective = groupId != null &&
        groupId.isNotEmpty &&
        (ref.watch(retrospectiveAccessProvider(groupId)).valueOrNull ?? false);

    final isAdmin = groupId != null &&
        groupId.isNotEmpty &&
        (account?.isGroupAdmin(groupId) ?? false);
    final hasIncompleteRatings = isAdmin &&
        (ref.watch(incompleteRatingsCountProvider(groupId)).valueOrNull ?? 0) >
            0;
    final settings = groupId != null
        ? ref.watch(groupSettingsProvider(groupId)).valueOrNull
        : null;
    final canSeeStats = isAdmin || (settings?.showPlayerStats ?? false);
    // Só consulta quando é admin; enquanto carrega, o item fica visível.
    final canSeeApplicants = FeatureFlags.externalPlayerInteractionsEnabled &&
        (!isAdmin ||
            (ref.watch(applicantsMenuVisibleProvider(groupId)).valueOrNull ??
                true));

    return FractionallySizedBox(
      heightFactor: .86,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        moreTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Recursos organizados por objetivo',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final group in _groups)
                    if (group.items.any((item) => isShellMenuItemVisible(
                          path: item.path,
                          isAdmin: isAdmin,
                          canSeeStats: canSeeStats,
                          requiresStatsPermission: item.statsPermission,
                          groupId: groupId,
                          canSeeReplays: canSeeReplays,
                          canSeeApplicants: canSeeApplicants,
                          isGroupGuest: activePlayer?.isGuest ?? false,
                          canSeeRetrospective: canSeeRetrospective,
                        ))) ...[
                      Text(
                        group.label.toUpperCase(),
                        style: theme.textTheme.labelSmall,
                      ),
                      const SizedBox(height: 8),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth < 320 ? 1 : 2;
                          const gap = 8.0;
                          final itemWidth =
                              (constraints.maxWidth - gap * (columns - 1)) /
                                  columns;
                          final visibleItems = group.items.where((item) {
                            return isShellMenuItemVisible(
                              path: item.path,
                              isAdmin: isAdmin,
                              canSeeStats: canSeeStats,
                              requiresStatsPermission: item.statsPermission,
                              groupId: groupId,
                              canSeeReplays: canSeeReplays,
                              canSeeApplicants: canSeeApplicants,
                              isGroupGuest: activePlayer?.isGuest ?? false,
                              canSeeRetrospective: canSeeRetrospective,
                            );
                          });

                          return Wrap(
                            spacing: gap,
                            runSpacing: gap,
                            children: [
                              for (final item in visibleItems)
                                SizedBox(
                                  width: itemWidth,
                                  child: PrototypeMenuTile(
                                    icon: Icon(item.icon),
                                    badgeIcon: item.path == '/app/groups' &&
                                            hasIncompleteRatings
                                        ? const Icon(Icons.warning_rounded,
                                            size: 15,
                                            color: AppColors.amber500,
                                            semanticLabel:
                                                'Avaliações incompletas')
                                        : null,
                                    title: item.label,
                                    badgeLabel:
                                        item.path == '/app/retrospectiva'
                                            ? 'Novo'
                                            : null,
                                    onTap: () {
                                      Navigator.pop(context);
                                      context.go(item.path);
                                    },
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                    ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MoreGroup {
  final String label;
  final List<_MoreItem> items;

  const _MoreGroup({required this.label, required this.items});
}

class _MoreItem {
  final IconData icon;
  final String label;
  final String path;
  final bool statsPermission;

  const _MoreItem({
    required this.icon,
    required this.label,
    required this.path,
    this.statsPermission = false,
  });
}
