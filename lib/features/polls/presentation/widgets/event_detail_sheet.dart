import 'package:flutter/material.dart';
import '../../../../core/utils/money_input.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/realtime/realtime_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/presentation/widgets/confirm_dialog.dart';
import '../../../../shared/presentation/widgets/participation_history_sheet.dart';
import '../../../auth/presentation/providers/account_store.dart';
import '../../../dashboard/presentation/providers/dashboard_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../payments/presentation/providers/payments_provider.dart';
import '../../../payments/presentation/widgets/create_event_charge_sheet.dart';
import '../../../../core/api/api_constants.dart';
import '../../data/datasources/polls_remote_datasource.dart';
import '../../domain/entities/poll_detail.dart';
import '../providers/polls_provider.dart';
import 'close_poll_sheet.dart';
import 'admin_panel_header.dart';
import 'admin_response_row.dart';
import '../../../../core/share/share_links.dart';

class EventDetailSheet extends ConsumerStatefulWidget {
  final PollDetail poll;
  final String groupId;
  final bool isAdmin;
  final ValueChanged<PollDetail> onUpdated;
  final VoidCallback? onDeleted;

  const EventDetailSheet({
    super.key,
    required this.poll,
    required this.groupId,
    required this.isAdmin,
    required this.onUpdated,
    this.onDeleted,
  });

  @override
  ConsumerState<EventDetailSheet> createState() => _EventDetailSheetState();
}

class _EventDetailSheetState extends ConsumerState<EventDetailSheet> {
  late PollDetail _poll;
  bool _saving = false;
  bool _adminOpen = false;
  bool _detailsOpen = false;
  int _tab = 0; // 0 = Resultados, 1 = Presenças

  final _titleCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _costAmountCtrl = TextEditingController();
  String _costTypeDraft = '';

  // Admin member vote state: playerId → selected option id
  final Map<String, String?> _memberSelections = {};

  // Local guest cache: playerId → guests (optimistic, supplements API data)
  final Map<String, List<PollGuest>> _localGuests = {};

  @override
  void initState() {
    super.initState();
    _poll = widget.poll;
    _resetDetailsDraft();
    // Seed local guest cache from poll data
    for (final v in _poll.votes ?? <PollVote>[]) {
      if (v.guests.isNotEmpty) {
        _localGuests[_playerKey(v.playerId)] = List.of(v.guests);
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    _costAmountCtrl.dispose();
    super.dispose();
  }

  PollsRemoteDataSource get _ds => ref.read(pollsDsProvider);

  Future<void> _openEventCharge() async {
    try {
      final poll = await _ds.getPoll(widget.groupId, _poll.id);
      final response = await ref
          .read(dioProvider)
          .get(ApiConstants.groupById(widget.groupId));
      final envelope = response.data;
      final data = envelope is Map && envelope.containsKey('data')
          ? envelope['data']
          : envelope;
      final rawPlayers = data is Map ? data['players'] : null;
      if (rawPlayers is! List) {
        throw StateError('Lista de jogadores indisponível');
      }
      final yes = poll.options
          .where((o) => o.text.trim().toLowerCase() == 'sim')
          .firstOrNull;
      if (yes == null) throw StateError('Evento sem opção de confirmação');
      final votes = (poll.votes ?? <PollVote>[])
          .where((v) => v.optionId == yes.id)
          .toList();
      final byId = <String, EventChargePlayer>{};
      final excludedGuests = <String>{};
      for (final raw in rawPlayers.whereType<Map>()) {
        final id = raw['id']?.toString() ?? '';
        if (raw['isGuest'] == true && raw['userId'] != null) {
          excludedGuests.add(id);
          continue;
        }
        if (id.isEmpty ||
            (raw['status'] != 1 && !votes.any((v) => v.playerId == id))) {
          continue;
        }
        final vote = votes.where((v) => v.playerId == id).firstOrNull;
        byId[id] = EventChargePlayer(
            id: id,
            name: raw['name']?.toString() ?? '',
            confirmed: vote != null,
            guests: vote?.guests ?? const []);
      }
      for (final vote in votes) {
        if (excludedGuests.contains(vote.playerId)) continue;
        byId.putIfAbsent(
            vote.playerId,
            () => EventChargePlayer(
                id: vote.playerId,
                name: vote.playerName,
                confirmed: true,
                guests: vote.guests));
      }
      final players = byId.values.toList()
        ..sort((a, b) {
          if (a.confirmed != b.confirmed) return a.confirmed ? -1 : 1;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
      if (!mounted) return;
      final saved = await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => CreateEventChargeSheet(
              title: poll.title,
              players: players,
              initialAmount:
                  poll.costType == 'individual' ? poll.costAmount : null,
              onSubmit: (dto) async {
                await ref
                    .read(paymentsDsProvider)
                    .createEventCharge(widget.groupId, poll.id, dto);
              }));
      if (saved == true && mounted) {
        ref.invalidate(extraChargesProvider(widget.groupId));
        ref.invalidate(myExtraChargesProvider(widget.groupId));
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cobrança do evento criada.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text('Não foi possível carregar os participantes do evento.')));
      }
    }
  }

  Future<void> _refreshFromRealtime() async {
    if (_saving) return;
    try {
      final updated = await _ds.getPoll(widget.groupId, _poll.id);
      if (!mounted) return;
      setState(() {
        _poll = updated;
        _localGuests
          ..clear()
          ..addEntries((updated.votes ?? <PollVote>[])
              .where((v) => v.guests.isNotEmpty)
              .map((v) => MapEntry(
                    _playerKey(v.playerId),
                    List<PollGuest>.of(v.guests),
                  )));
      });
      widget.onUpdated(updated);
    } catch (_) {
      if (mounted) Navigator.of(context).maybePop();
    }
  }

  void _resetDetailsDraft() {
    _titleCtrl.text = _poll.title;
    _descriptionCtrl.text = _poll.description ?? '';
    _costTypeDraft = _poll.costType ?? '';
    _costAmountCtrl.text = _poll.costAmount != null
        ? _poll.costAmount!.toStringAsFixed(2).replaceAll('.', ',')
        : '';
  }

  String? get _myVote =>
      _poll.myVotedOptionIds.isNotEmpty ? _poll.myVotedOptionIds.first : null;

  String _playerKey(String? id) =>
      (id ?? '').trim().toLowerCase().replaceAll(RegExp(r'[{}]'), '');

  String? get _myPlayerId {
    final resolved = ref.read(activePlayerProvider)?.playerId;
    if (resolved != null && resolved.isNotEmpty) return resolved;
    return ref.read(accountStoreProvider).activeAccount?.activePlayerId;
  }

  String get _myPlayerName =>
      ref.read(activePlayerProvider)?.playerName ??
      ref.read(accountStoreProvider).activeAccount?.name ??
      '';

  String? get _goingOptionId {
    try {
      return _poll.options
          .firstWhere(
            (o) => o.text.toLowerCase() == 'sim',
          )
          .id;
    } catch (_) {
      return _poll.options.isNotEmpty ? _poll.options.first.id : null;
    }
  }

  bool get _iVotedToGo {
    final goId = _goingOptionId;
    return goId != null && _poll.myVotedOptionIds.contains(goId);
  }

  List<PollGuest> _guestsForPlayer(String playerId) {
    final key = _playerKey(playerId);
    if (_localGuests.containsKey(key)) {
      return _localGuests[key]!;
    }
    final vote =
        _poll.votes?.where((v) => _playerKey(v.playerId) == key).firstOrNull;
    return vote?.guests ?? const [];
  }

  List<PollVote> _votesForOption(PollOption option) {
    return _poll.votes?.where((v) => v.optionId == option.id).toList() ??
        <PollVote>[];
  }

  int _optionPresenceCount(PollOption option) {
    final votes = _votesForOption(option);
    if (option.text.toLowerCase() != 'sim') {
      return option.voteCount;
    }
    return option.voteCount +
        votes.fold<int>(
            0, (sum, vote) => sum + _guestsForPlayer(vote.playerId).length);
  }

  int get _eventPresenceTotal {
    try {
      final option =
          _poll.options.firstWhere((o) => o.text.toLowerCase() == 'sim');
      return _optionPresenceCount(option);
    } catch (_) {
      return 0;
    }
  }

  List<PollGuest> get _myGuests {
    final myId = _myPlayerId;
    if (myId == null) return const [];
    return _guestsForPlayer(myId);
  }

  String _formatDate(String? d) {
    if (d == null) return '';
    final p = d.split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : d;
  }

  String? _formatCost() {
    if (_poll.costType == null || _poll.costType!.isEmpty) return null;
    final label =
        _poll.costType == 'individual' ? 'por pessoa' : 'rateio grupo';
    if (_poll.costAmount != null) {
      return 'R\$ ${_poll.costAmount!.toStringAsFixed(2)} $label';
    }
    return label;
  }

  Future<void> _vote(String optionId) async {
    if (_saving) return;
    final isRemoving = _myVote == optionId;
    setState(() => _saving = true);
    try {
      final updated = isRemoving
          ? await _ds.removeVote(widget.groupId, _poll.id)
          : await _ds.castVote(widget.groupId, _poll.id, [optionId]);
      setState(() {
        _poll = updated;
        // Reseed local guests from updated poll data
        for (final v in updated.votes ?? <PollVote>[]) {
          final key = _playerKey(v.playerId);
          if (!_localGuests.containsKey(key) && v.guests.isNotEmpty) {
            _localGuests[key] = List.of(v.guests);
          }
        }
        // If user unvoted, clear their local guests
        if (isRemoving) {
          final myId = _myPlayerId;
          if (myId != null) _localGuests.remove(_playerKey(myId));
        }
      });
      widget.onUpdated(updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Erro ao votar: $e'),
              backgroundColor: AppColors.rose500),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _adminVote(String playerId, String? optionId) async {
    if (optionId == null) return;
    setState(() => _saving = true);
    try {
      final updated = await _ds
          .adminCastVote(widget.groupId, _poll.id, playerId, [optionId]);
      setState(() {
        _poll = updated;
        _memberSelections[playerId] = optionId;
      });
      widget.onUpdated(updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Erro: $e'), backgroundColor: AppColors.rose500),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _closePoll() async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.transparent,
      builder: (_) => ClosePollSheet(pollTitle: _poll.title),
    );
    if (result == null) return;
    setState(() => _saving = true);
    try {
      await _ds.closePoll(widget.groupId, _poll.id, result);
      final updated = await _ds.getPoll(widget.groupId, _poll.id);
      setState(() => _poll = updated);
      widget.onUpdated(updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Erro: $e'), backgroundColor: AppColors.rose500),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reopenPoll() async {
    setState(() => _saving = true);
    try {
      await _ds.reopenPoll(widget.groupId, _poll.id);
      final updated = await _ds.getPoll(widget.groupId, _poll.id);
      setState(() => _poll = updated);
      widget.onUpdated(updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Erro: $e'), backgroundColor: AppColors.rose500),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deletePoll() async {
    final confirm = await showConfirmDialog(
      context: context,
      title: 'Excluir evento',
      message: 'Deseja excluir "${_poll.title}"?',
      confirmLabel: 'Excluir',
      danger: true,
    );
    if (!confirm) return;
    setState(() => _saving = true);
    try {
      await _ds.deletePoll(widget.groupId, _poll.id);
      widget.onDeleted?.call();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Erro: $e'), backgroundColor: AppColors.rose500),
        );
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _saveDetails() async {
    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Informe o nome do evento.')));
      return;
    }
    final amountText = _costAmountCtrl.text.trim().replaceAll(',', '.');
    final amount = amountText.isEmpty ? null : double.tryParse(amountText);
    if (amountText.isNotEmpty && amount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe um valor válido.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await _ds.updatePollDetails(widget.groupId, _poll.id, {
        'title': _titleCtrl.text.trim(),
        'description': _descriptionCtrl.text.trim(),
        'costType': _costTypeDraft.isNotEmpty ? _costTypeDraft : '',
        'costAmount': _costTypeDraft.isEmpty ? 0 : (amount ?? 0),
      });
      final updated = await _ds.getPoll(widget.groupId, _poll.id);
      setState(() {
        _poll = updated;
        _detailsOpen = false;
      });
      _resetDetailsDraft();
      widget.onUpdated(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Evento atualizado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Erro: $e'), backgroundColor: AppColors.rose500),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleAllowGuests() async {
    final next = !_poll.allowGuests;
    setState(() => _saving = true);
    try {
      await _ds.setAllowGuests(widget.groupId, _poll.id, next);
      final updated = _poll.copyWith(allowGuests: next);
      setState(() => _poll = updated);
      widget.onUpdated(updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Erro: $e'), backgroundColor: AppColors.rose500),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showAddGuestForm() async {
    if (!_poll.isAcceptingVotes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('O prazo deste evento já encerrou.')),
      );
      return;
    }
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.transparent,
      builder: (_) => _AddGuestSheet(
        onAdd: (name, isAdult) => _addGuest(name, isAdult),
      ),
    );
  }

  Future<void> _addGuest(String name, bool isAdult) async {
    if (!_poll.isAcceptingVotes) return;
    final myId = _myPlayerId;
    if (myId == null) return;

    final tempId = 'tmp_${DateTime.now().millisecondsSinceEpoch}';
    final optimistic = PollGuest(id: tempId, name: name, isAdult: isAdult);
    final myKey = _playerKey(myId);
    setState(() {
      _localGuests[myKey] = [..._guestsForPlayer(myId), optimistic];
    });

    try {
      final saved = await _ds.addGuest(widget.groupId, _poll.id, {
        'guestName': name,
        'name': name,
        'isAdult': isAdult,
      });
      if (mounted) {
        setState(() {
          final list = List<PollGuest>.of(_localGuests[myKey] ?? []);
          final idx = list.indexWhere((g) => g.id == tempId);
          if (idx >= 0) {
            list[idx] = saved;
          } else {
            list.add(saved);
          }
          _localGuests[myKey] = list;
        });
      }
    } catch (_) {
      // Backend may not support guests yet; keep local state
    }
  }

  Future<void> _removeGuest(PollGuest guest) async {
    if (!_poll.isAcceptingVotes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('O prazo deste evento já encerrou.')),
      );
      return;
    }
    final myId = _myPlayerId;
    if (myId == null) return;
    final myKey = _playerKey(myId);
    setState(() {
      _localGuests[myKey] =
          _guestsForPlayer(myId).where((g) => g.id != guest.id).toList();
    });
    try {
      await _ds.removeGuest(widget.groupId, _poll.id, guest.id);
    } catch (_) {
      // Backend may not support guests yet; local removal is enough
    }
  }

  Widget _detailsEditor(bool isDark) {
    final border = isDark ? AppColors.slate700 : AppColors.slate200;
    final bg = isDark ? AppColors.slate800 : AppColors.slate50;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Editar evento',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.slate200 : AppColors.slate700,
              )),
          const SizedBox(height: 8),
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(
                labelText: 'Nome do evento', isDense: true),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descriptionCtrl,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Descrição',
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _costTypeDraft.isEmpty ? null : _costTypeDraft,
                decoration:
                    const InputDecoration(labelText: 'Custo', isDense: true),
                items: const [
                  DropdownMenuItem(value: '', child: Text('Sem custo')),
                  DropdownMenuItem(
                      value: 'individual', child: Text('Individual')),
                  DropdownMenuItem(value: 'group', child: Text('Grupo')),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _costTypeDraft = value ?? ''),
              ),
            ),
            const SizedBox(width: 10),
            if (_costTypeDraft.isNotEmpty)
              SizedBox(
                width: 110,
                child: TextField(
                  controller: _costAmountCtrl,
                  inputFormatters: [MoneyInputFormatter()],
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Valor',
                      isDense: true),
                ),
              ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            ElevatedButton.icon(
              onPressed: _saving ? null : _saveDetails,
              icon: _saving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.onDark))
                  : const Icon(Icons.check_rounded, size: 16),
              label: const Text('Salvar'),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _saving
                  ? null
                  : () => setState(() {
                        _detailsOpen = false;
                        _resetDetailsDraft();
                      }),
              child: const Text('Cancelar'),
            ),
          ]),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Mantém o vínculo do jogador sincronizado quando a patota ativa termina
    // de carregar depois que o bottom sheet já foi aberto.
    ref.watch(activePlayerProvider);
    ref.listen<AsyncValue<BratnavaRealtimeEvent>>(
      realtimeEventsProvider(widget.groupId),
      (_, next) {
        next.whenData((event) {
          if (event.type == 'poll.changed' &&
              event.pollId?.toLowerCase() == _poll.id.toLowerCase()) {
            _refreshFromRealtime();
          }
        });
      },
    );

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final guestRestricted =
        ref.watch(activePlayerProvider)?.isGuest == true && !_poll.allowGuests;
    final icon = _poll.eventIcon ?? '📅';
    final cost = _formatCost();
    final total = _poll.options.fold<int>(
      0,
      (sum, opt) => sum + opt.voteCount,
    );

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (_, controller) => Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.slate900 : AppColors.onDark,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle
            const SizedBox(height: 8),
            Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.slate300,
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 4),

            // Content
            Expanded(
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  // ── Header ──
                  Row(
                    children: [
                      Text(icon, style: const TextStyle(fontSize: 32)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_poll.title,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: isDark
                                      ? AppColors.onDark
                                      : AppColors.slate900,
                                )),
                            if (_poll.description != null)
                              Text(_poll.description!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: isDark
                                        ? AppColors.slate400
                                        : AppColors.slate500,
                                  )),
                          ],
                        ),
                      ),
                      _StatusChip(isOpen: _poll.isOpen),
                      IconButton(
                        tooltip: 'Compartilhar evento',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.share_outlined,
                            size: 20,
                            color: isDark
                                ? AppColors.slate400
                                : AppColors.slate500),
                        onPressed: () => shareLink(
                            context, ShareLinks.poll(_poll.id),
                            text: _poll.title),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ── Meta info ──
                  Wrap(spacing: 12, runSpacing: 6, children: [
                    if (_poll.eventDate != null)
                      _InfoChip(
                          icon: Icons.calendar_today_outlined,
                          label:
                              '${_formatDate(_poll.eventDate)}${_poll.eventTime != null ? ' às ${_poll.eventTime}' : ''}'),
                    if (_poll.eventLocation != null)
                      _InfoChip(
                          icon: Icons.location_on_outlined,
                          label: _poll.eventLocation!),
                    if (cost != null)
                      _InfoChip(
                          icon: Icons.attach_money,
                          label: cost,
                          color: AppColors.warningLight),
                    _InfoChip(
                        icon: Icons.groups_2_outlined,
                        label:
                            '${_poll.totalVoters} ${_poll.totalVoters == 1 ? 'voto' : 'votos'} · $_eventPresenceTotal ${_eventPresenceTotal == 1 ? 'presença' : 'presenças'}'),
                    if (_poll.deadlineDate != null)
                      _InfoChip(
                        icon: Icons.schedule,
                        label:
                            'Prazo: ${_formatDate(_poll.deadlineDate)}${_poll.deadlineTime != null ? ' às ${_poll.deadlineTime}' : ''}',
                        color: _poll.deadlinePassed
                            ? AppColors.prototypeDanger
                            : null,
                      ),
                  ]),
                  if (widget.isAdmin && _detailsOpen) ...[
                    const SizedBox(height: 12),
                    _detailsEditor(isDark),
                  ],
                  const SizedBox(height: 20),

                  // ── RSVP buttons ──
                  if (_poll.isOpen && guestRestricted) ...[
                    const Text('Este evento não permite convidados.'),
                    if (_myVote != null)
                      TextButton(
                        onPressed: _saving ? null : () => _vote(_myVote!),
                        child: const Text('Remover resposta'),
                      ),
                    const SizedBox(height: 20),
                  ],
                  if (_poll.isOpen && !guestRestricted) ...[
                    Text('SUA RESPOSTA',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 1.2,
                          color:
                              isDark ? AppColors.slate500 : AppColors.slate400,
                        )),
                    const SizedBox(height: 8),
                    Row(
                      children: _poll.options.map((opt) {
                        final isSelected =
                            _poll.myVotedOptionIds.contains(opt.id);
                        final rsvpSymbol = opt.text == 'Sim'
                            ? '✓'
                            : opt.text == 'Não'
                                ? '✕'
                                : '~';
                        final selBg = opt.text == 'Sim'
                            ? AppColors.primaryPressed
                            : opt.text == 'Não'
                                ? AppColors.prototypeDanger
                                : AppColors.warningLight;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _RsvpButton(
                              label: opt.text,
                              symbol: rsvpSymbol,
                              isSelected: isSelected,
                              saving: _saving,
                              onTap: () => _vote(opt.id),
                              selectedBg: selBg,
                              selectedBorder: selBg,
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    // ── Guest section (visible only when allowGuests is on and user voted "Sim") ──
                    if (_poll.allowGuests && _iVotedToGo) ...[
                      const SizedBox(height: 12),
                      _GuestSection(
                        myGuests: _myGuests,
                        myPlayerName: _myPlayerName,
                        onAdd: _showAddGuestForm,
                        onRemove: _removeGuest,
                        isDark: isDark,
                        isAcceptingVotes: _poll.isAcceptingVotes,
                      ),
                    ],
                    const SizedBox(height: 20),
                  ],

                  // ── Tab switcher ──
                  Container(
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color:
                              isDark ? AppColors.slate700 : AppColors.slate100,
                        ),
                      ),
                    ),
                    child: Row(children: [
                      _TabChip(
                          label: 'Resultados ($total)',
                          selected: _tab == 0,
                          onTap: () => setState(() => _tab = 0),
                          isDark: isDark),
                      _TabChip(
                          label: 'Presenças',
                          selected: _tab == 1,
                          onTap: () => setState(() => _tab = 1),
                          isDark: isDark),
                    ]),
                  ),
                  const SizedBox(height: 12),

                  // ── Tab: Resultados ──
                  if (_tab == 0)
                    ..._poll.options.map((opt) {
                      final pct = total > 0 ? opt.voteCount / total : 0.0;
                      final voters = _votesForOption(opt)
                          .map((vote) => vote.playerName)
                          .toList();
                      const guestCount = 0;
                      final presenceCount = opt.voteCount;
                      final countLabel = opt.text.toLowerCase() == 'sim' &&
                              guestCount > 0
                          ? '${opt.voteCount} ${opt.voteCount == 1 ? 'voto' : 'votos'} + $guestCount ${guestCount == 1 ? 'convidado' : 'convidados'} = $presenceCount ${presenceCount == 1 ? 'presença' : 'presenças'}'
                          : '$presenceCount ${_poll.isEvent ? (presenceCount == 1 ? 'presença' : 'presenças') : (presenceCount == 1 ? 'voto' : 'votos')}';
                      return _ResultBar(
                        label: opt.text,
                        pct: pct,
                        showVoters: _poll.showVotes,
                        voters: voters,
                        isDark: isDark,
                        countLabel: countLabel,
                      );
                    }),

                  // ── Tab: Presenças ──
                  if (_tab == 1)
                    _PresencasContent(
                      groupId: widget.groupId,
                      poll: _poll,
                      goingOptionId: _goingOptionId,
                      guestsForPlayer: _guestsForPlayer,
                      isDark: isDark,
                    ),

                  // ── Admin panel ──
                  if (widget.isAdmin) ...[
                    const SizedBox(height: 20),
                    _AdminPanel(
                      open: _adminOpen,
                      onToggle: () => setState(() => _adminOpen = !_adminOpen),
                      isDark: isDark,
                      child: _adminOpen
                          ? _AdminContent(
                              groupId: widget.groupId,
                              poll: _poll,
                              saving: _saving,
                              selections: _memberSelections,
                              onVote: _adminVote,
                              onHistory: (member) =>
                                  showParticipationHistorySheet(
                                context: context,
                                playerName: member.playerName,
                                history: _ds.fetchParticipationHistory(
                                    widget.groupId, _poll.id, member.playerId),
                              ),
                              onClose: _closePoll,
                              onReopen: _reopenPoll,
                              onDelete: _deletePoll,
                              onEditDetails: () {
                                setState(() {
                                  _detailsOpen = !_detailsOpen;
                                  if (_detailsOpen) _resetDetailsDraft();
                                });
                              },
                              onToggleAllowGuests: _toggleAllowGuests,
                              onCreateCharge: _openEventCharge,
                              isDark: isDark,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Reusable sub-widgets ───────────────────────────────────────────────────────

class _TabChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool isDark;

  const _TabChip(
      {required this.label,
      required this.selected,
      required this.onTap,
      required this.isDark});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.only(bottom: 8, right: 16),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected
                  ? (isDark ? AppColors.onDark : AppColors.slate900)
                  : AppColors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: selected
                ? (isDark ? AppColors.onDark : AppColors.slate900)
                : (isDark ? AppColors.slate500 : AppColors.slate400),
          ),
        ),
      ),
    );
  }
}

class _GuestSection extends StatelessWidget {
  final List<PollGuest> myGuests;
  final String myPlayerName;
  final VoidCallback onAdd;
  final ValueChanged<PollGuest> onRemove;
  final bool isDark;
  final bool isAcceptingVotes;

  const _GuestSection({
    required this.myGuests,
    required this.myPlayerName,
    required this.onAdd,
    required this.onRemove,
    required this.isDark,
    required this.isAcceptingVotes,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = isDark ? AppColors.slate500 : AppColors.slate400;
    final divColor = isDark ? AppColors.slate700 : AppColors.slate100;

    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: divColor)),
      ),
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.group_add_outlined, size: 13, color: labelColor),
              const SizedBox(width: 5),
              Text('MEUS CONVIDADOS',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 1.2,
                      color: labelColor)),
              const Spacer(),
              if (isAcceptingVotes)
                GestureDetector(
                  onTap: onAdd,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.onDark : AppColors.slate900,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('+ Adicionar',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: isDark
                                ? AppColors.slate900
                                : AppColors.onDark)),
                  ),
                )
              else
                Text('Prazo encerrado',
                    style: TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                        color:
                            isDark ? AppColors.slate500 : AppColors.slate400)),
            ],
          ),
          const SizedBox(height: 8),
          if (myGuests.isNotEmpty)
            ...myGuests.map((g) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              isDark ? AppColors.slate800 : AppColors.slate100,
                          border: Border.all(
                              color: isDark
                                  ? AppColors.slate700
                                  : AppColors.slate200),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          g.name.isNotEmpty ? g.name[0].toUpperCase() : '?',
                          style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppColors.slate400
                                  : AppColors.slate500),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                          child: RichText(
                              text: TextSpan(children: [
                        TextSpan(
                            text: g.name,
                            style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? AppColors.slate200
                                    : AppColors.slate700)),
                        TextSpan(
                            text: '  ${g.isAdult ? 'Adulto' : 'Criança'}',
                            style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? AppColors.slate500
                                    : AppColors.slate400)),
                      ]))),
                      GestureDetector(
                        onTap: () => onRemove(g),
                        child: Icon(Icons.close,
                            size: 14,
                            color: isDark
                                ? AppColors.slate600
                                : AppColors.slate300),
                      ),
                    ],
                  ),
                ))
          else
            Text('Nenhum convidado ainda.',
                style: TextStyle(
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    color: isDark ? AppColors.slate500 : AppColors.slate400)),
        ],
      ),
    );
  }
}

class _PresencasContent extends StatelessWidget {
  final String groupId;
  final PollDetail poll;
  final String? goingOptionId;
  final List<PollGuest> Function(String) guestsForPlayer;
  final bool isDark;

  const _PresencasContent({
    required this.groupId,
    required this.poll,
    required this.goingOptionId,
    required this.guestsForPlayer,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final goId = goingOptionId;
    final goingVoters = goId == null
        ? (poll.votes ?? <PollVote>[])
        : (poll.votes?.where((v) => v.optionId == goId).toList() ??
            <PollVote>[]);

    if (goingVoters.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text('Nenhuma presença confirmada ainda.',
            style: TextStyle(
                fontSize: 13,
                color: isDark ? AppColors.slate400 : AppColors.slate500)),
      );
    }

    final nameColor = isDark ? AppColors.slate200 : AppColors.slate700;
    final guestColor = isDark ? AppColors.slate400 : AppColors.slate500;
    final divColor = isDark ? AppColors.slate800 : AppColors.slate100;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: goingVoters.map((vote) {
        final guests = guestsForPlayer(vote.playerId);
        return Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  const Icon(Icons.check_circle_outline,
                      size: 15, color: AppColors.green500),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      vote.playerName,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: nameColor,
                      ),
                    ),
                  ),
                ]),
              ),
              ...guests.map((g) => Padding(
                    padding: const EdgeInsets.only(left: 21, bottom: 6),
                    child: Text(
                      '${g.name} (Convidado de ${vote.playerName} - ${g.isAdult ? 'Adulto' : 'Criança'})',
                      style: TextStyle(fontSize: 12, color: guestColor),
                    ),
                  )),
              Divider(height: 1, color: divColor),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _AddGuestSheet extends StatefulWidget {
  final void Function(String name, bool isAdult) onAdd;
  const _AddGuestSheet({required this.onAdd});

  @override
  State<_AddGuestSheet> createState() => _AddGuestSheetState();
}

class _AddGuestSheetState extends State<_AddGuestSheet> {
  final _ctrl = TextEditingController();
  bool _isAdult = true;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _ctrl.text.trim();
    if (name.isEmpty) return;
    widget.onAdd(name, _isAdult);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.slate900 : AppColors.onDark;
    final border = isDark ? AppColors.slate700 : AppColors.slate200;

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                  child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.onDark.withValues(alpha: 0.2)
                      : AppColors.darkApp.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(2),
                ),
              )),
              const SizedBox(height: 16),
              Text('Adicionar convidado',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.onDark : AppColors.slate900,
                  )),
              const SizedBox(height: 16),
              TextField(
                controller: _ctrl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: 'Nome do convidado',
                  filled: true,
                  fillColor: isDark ? AppColors.slate800 : AppColors.slate50,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: border),
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 12),
              // Adulto / Criança toggle
              Row(children: [
                _TypeButton(
                  label: 'Adulto',
                  selected: _isAdult,
                  onTap: () => setState(() => _isAdult = true),
                  isDark: isDark,
                ),
                const SizedBox(width: 8),
                _TypeButton(
                  label: 'Criança',
                  selected: !_isAdult,
                  onTap: () => setState(() => _isAdult = false),
                  isDark: isDark,
                ),
              ]),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.slate900,
                    foregroundColor: AppColors.onDark,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Confirmar',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypeButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool isDark;

  const _TypeButton(
      {required this.label,
      required this.selected,
      required this.onTap,
      required this.isDark});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.slate900
              : (isDark ? AppColors.slate800 : AppColors.slate100),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: selected
                  ? AppColors.slate900
                  : (isDark ? AppColors.slate700 : AppColors.slate200)),
        ),
        child: Text(label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected
                  ? AppColors.onDark
                  : (isDark ? AppColors.slate400 : AppColors.slate600),
            )),
      ),
    );
  }
}

class _RsvpButton extends StatelessWidget {
  final String label;
  final String symbol;
  final bool isSelected;
  final bool saving;
  final VoidCallback onTap;
  final Color selectedBg;
  final Color selectedBorder;

  const _RsvpButton({
    required this.label,
    required this.symbol,
    required this.isSelected,
    required this.saving,
    required this.onTap,
    required this.selectedBg,
    required this.selectedBorder,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final idleBorder = isDark ? AppColors.slate700 : AppColors.slate200;
    final idleText = isDark ? AppColors.slate300 : AppColors.slate600;

    return GestureDetector(
      onTap: saving ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? selectedBg : AppColors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? selectedBorder : idleBorder,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(symbol,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? AppColors.onDark : idleText,
                )),
            const SizedBox(width: 5),
            Text(label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: isSelected ? AppColors.onDark : idleText,
                )),
          ],
        ),
      ),
    );
  }
}

class _ResultBar extends StatelessWidget {
  final String label;
  final double pct;
  final bool showVoters;
  final List<String> voters;
  final bool isDark;
  final String countLabel;

  const _ResultBar({
    required this.label,
    required this.pct,
    required this.showVoters,
    required this.voters,
    required this.isDark,
    this.countLabel = 'votos',
  });

  @override
  Widget build(BuildContext context) {
    final divColor = isDark ? AppColors.slate800 : AppColors.slate100;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Divider(height: 1, color: divColor),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                      child: Text(label,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? AppColors.slate200
                                  : AppColors.slate700))),
                  Text('$countLabel  ${(pct * 100).round()}%',
                      style: TextStyle(
                          fontSize: 12,
                          color: isDark
                              ? AppColors.slate400
                              : AppColors.slate500)),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 3,
                  backgroundColor:
                      isDark ? AppColors.slate800 : AppColors.slate100,
                  valueColor: const AlwaysStoppedAnimation(AppColors.slate900),
                ),
              ),
              if (showVoters && voters.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(voters.join(', '),
                    style: TextStyle(
                        fontSize: 11,
                        color:
                            isDark ? AppColors.slate500 : AppColors.slate400)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  final bool isOpen;
  const _StatusChip({required this.isOpen});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isOpen ? AppColors.green50 : AppColors.slate100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: isOpen ? AppColors.green200 : AppColors.slate200),
        ),
        child: Text(isOpen ? 'Aberto' : 'Encerrado',
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isOpen ? AppColors.primaryPressed : AppColors.slate500)),
      );
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  const _InfoChip({required this.icon, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final c = color ?? (isDark ? AppColors.slate400 : AppColors.slate500);
    final availableWidth = MediaQuery.sizeOf(context).width - 40;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: availableWidth),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 13, color: c),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: TextStyle(fontSize: 12, color: c),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminPanel extends StatelessWidget {
  final bool open;
  final VoidCallback onToggle;
  final bool isDark;
  final Widget child;

  const _AdminPanel(
      {required this.open,
      required this.onToggle,
      required this.isDark,
      required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.slate800 : AppColors.slate50,
        borderRadius: BorderRadius.circular(12),
        border:
            Border.all(color: isDark ? AppColors.slate700 : AppColors.slate200),
      ),
      child: Column(
        children: [
          AdminPanelHeader(
              open: open,
              onTap: onToggle,
              isDark: isDark,
              subtitle: 'Gerencie o evento e as respostas'),
          if (open) child,
        ],
      ),
    );
  }
}

class _AdminContent extends StatelessWidget {
  final String groupId;
  final PollDetail poll;
  final bool saving;
  final Map<String, String?> selections;
  final Function(String playerId, String? optionId) onVote;
  final VoidCallback onClose;
  final VoidCallback onReopen;
  final VoidCallback onDelete;
  final VoidCallback onEditDetails;
  final VoidCallback onToggleAllowGuests;
  final VoidCallback onCreateCharge;
  final ValueChanged<PollMemberVote> onHistory;
  final bool isDark;

  const _AdminContent({
    required this.groupId,
    required this.poll,
    required this.saving,
    required this.selections,
    required this.onVote,
    required this.onClose,
    required this.onReopen,
    required this.onDelete,
    required this.onEditDetails,
    required this.onToggleAllowGuests,
    required this.onCreateCharge,
    required this.onHistory,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final members = poll.members ?? [];

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(color: isDark ? AppColors.slate700 : AppColors.slate200),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: Text('Respostas dos membros',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color:
                            isDark ? AppColors.slate200 : AppColors.slate700))),
            Text('${members.length} pessoas',
                style: TextStyle(
                    fontSize: 12,
                    color: isDark ? AppColors.slate400 : AppColors.slate500)),
          ]),
          const SizedBox(height: 10),
          if (members.isNotEmpty)
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: members.length,
              separatorBuilder: (_, __) => const SizedBox(height: 5),
              itemBuilder: (context, index) {
                final m = members[index];
                final voted =
                    m.votedOptionIds.isNotEmpty ? m.votedOptionIds.first : null;
                final current = selections[m.playerId] ?? voted;
                return AdminResponseRow(
                    name: m.playerName,
                    isDark: isDark,
                    onHistory: () => onHistory(m),
                    control: AdminSingleVotePicker(
                        options: poll.options,
                        selectedId: current,
                        enabled: !saving,
                        event: true,
                        onSelected: (v) => onVote(m.playerId, v)));
              },
            )
          else
            Text('Nenhuma resposta disponível.',
                style: TextStyle(
                    color: isDark ? AppColors.slate400 : AppColors.slate500)),
          const SizedBox(height: 16),
          Text('Gerenciar evento',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.slate200 : AppColors.slate700)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: _adminAction(
                    'Criar cobrança', Icons.payments_outlined, onCreateCharge,
                    primary: true)),
            const SizedBox(width: 8),
            Expanded(
                child:
                    _adminAction('Editar', Icons.edit_outlined, onEditDetails)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: _adminAction(
                    poll.allowGuests
                        ? 'Convidados: ativos'
                        : 'Convidados: inativos',
                    Icons.group_outlined,
                    onToggleAllowGuests)),
            const SizedBox(width: 8),
            Expanded(
                child: _adminAction(
                    poll.isOpen ? 'Encerrar' : 'Reabrir',
                    poll.isOpen ? Icons.lock_outline : Icons.lock_open,
                    poll.isOpen ? onClose : onReopen)),
          ]),
          const SizedBox(height: 8),
          SizedBox(
              width: double.infinity,
              child: _adminAction('Excluir', Icons.delete_outline, onDelete,
                  danger: true)),
        ],
      ),
    );
  }

  Widget _adminAction(String label, IconData icon, VoidCallback callback,
          {bool danger = false, bool primary = false}) =>
      OutlinedButton.icon(
        onPressed: saving ? null : callback,
        icon: Icon(icon, size: 16),
        label:
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
        style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            foregroundColor: primary
                ? Colors.white
                : danger
                    ? AppColors.prototypeDanger
                    : (isDark ? AppColors.slate200 : AppColors.slate700),
            backgroundColor: primary
                ? AppColors.green500
                : (isDark ? AppColors.slate900 : AppColors.onDark),
            side: BorderSide(
                color: primary
                    ? AppColors.green500
                    : danger
                        ? AppColors.prototypeDanger.withValues(alpha: .6)
                        : (isDark ? AppColors.slate600 : AppColors.slate300)),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            textStyle:
                const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10))),
      );
}
