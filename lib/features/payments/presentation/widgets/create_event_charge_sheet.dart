import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../polls/domain/entities/poll_detail.dart';
import 'payment_sheet_widgets.dart';

class EventChargePlayer {
  const EventChargePlayer(
      {required this.id,
      required this.name,
      required this.confirmed,
      required this.guests});
  final String id, name;
  final bool confirmed;
  final List<PollGuest> guests;
}

class CreateEventChargeSheet extends StatefulWidget {
  const CreateEventChargeSheet(
      {super.key,
      required this.title,
      required this.players,
      required this.onSubmit,
      this.initialAmount});
  final String title;
  final List<EventChargePlayer> players;
  final double? initialAmount;
  final Future<void> Function(Map<String, dynamic>) onSubmit;
  @override
  State<CreateEventChargeSheet> createState() => _CreateEventChargeSheetState();
}

class _CreateEventChargeSheetState extends State<CreateEventChargeSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.title);
  late final TextEditingController _amount = TextEditingController(
      text:
          widget.initialAmount?.toStringAsFixed(2).replaceAll('.', ',') ?? '');
  final Set<String> _people = {}, _guests = {};
  final Map<String, int> _extraAdults = {}, _extraChildren = {};
  bool _excludeChildren = false, _saving = false;

  @override
  void initState() {
    super.initState();
    _amount.addListener(_amountChanged);
    for (final p in widget.players.where((p) => p.confirmed)) {
      _people.add(p.id);
      _guests.addAll(p.guests.map((g) => g.id));
    }
  }

  void _amountChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _amount.removeListener(_amountChanged);
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  int _guestCount(EventChargePlayer p) =>
      p.guests
          .where(
              (g) => _guests.contains(g.id) && (!_excludeChildren || g.isAdult))
          .length +
      (_extraAdults[p.id] ?? 0) +
      (_excludeChildren ? 0 : (_extraChildren[p.id] ?? 0));

  Future<void> _save() async {
    final value = double.tryParse(_amount.text.trim().replaceAll(',', '.'));
    final rows = widget.players
        .where((p) => _people.contains(p.id) || _guestCount(p) > 0)
        .map((p) => {
              'playerId': p.id,
              'includePlayer': _people.contains(p.id),
              'guestIds': p.guests
                  .where((g) => _guests.contains(g.id))
                  .map((g) => g.id)
                  .toList(),
              'additionalAdults': _extraAdults[p.id] ?? 0,
              'additionalChildren': _extraChildren[p.id] ?? 0,
            })
        .toList();
    if (_name.text.trim().isEmpty ||
        value == null ||
        value <= 0 ||
        rows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Informe o nome, o valor e pelo menos uma pessoa para cobrar.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.onSubmit({
        'name': _name.text.trim(),
        'amount': value,
        'excludeChildren': _excludeChildren,
        'attendees': rows
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Não foi possível criar a cobrança. Confira os dados e tente novamente.')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final value = double.tryParse(_amount.text.replaceAll(',', '.')) ?? 0;
    return SheetContainer(
        isDark: dark,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SheetHandle(isDark: dark),
              const SizedBox(height: 16),
              Text('Cobrança do evento',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                  'Confira quem participou. A cobrança será registrada na data de hoje.',
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 16),
              FieldLabel('Nome *', dark),
              const SizedBox(height: 6),
              SheetField(controller: _name, isDark: dark),
              const SizedBox(height: 12),
              FieldLabel('Valor por pessoa (R\$) *', dark),
              const SizedBox(height: 6),
              SheetField(
                  controller: _amount,
                  isDark: dark,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]'))
                  ]),
              CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _excludeChildren,
                  title: const Text('Não cobrar crianças'),
                  subtitle: const Text(
                      'Crianças selecionadas não serão incluídas no valor.'),
                  onChanged: (v) =>
                      setState(() => _excludeChildren = v ?? false)),
              const SizedBox(height: 4),
              FieldLabel('Revise os participantes', dark),
              const SizedBox(height: 4),
              Text(
                  'Confirmados já estão marcados. Inclua ou retire pessoas conforme necessário.',
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              ...widget.players.map((p) {
                final guestCount = _guestCount(p);
                final selected = _people.contains(p.id);
                final units = (selected ? 1 : 0) + guestCount;
                return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                        border: Border.all(
                            color:
                                dark ? AppColors.slate700 : AppColors.slate200),
                        borderRadius: BorderRadius.circular(10)),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CheckboxListTile(
                              dense: true,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(p.name),
                              value: selected,
                              onChanged: (v) => setState(() {
                                    if (v == true) {
                                      _people.add(p.id);
                                    } else {
                                      _people.remove(p.id);
                                    }
                                  }),
                              subtitle: units > 0
                                  ? Text(
                                      '$units ${units == 1 ? 'pessoa' : 'pessoas'} · R\$ ${(units * value).toStringAsFixed(2).replaceAll('.', ',')}')
                                  : null),
                          ...p.guests.map((g) => CheckboxListTile(
                              dense: true,
                              contentPadding:
                                  const EdgeInsets.only(left: 25, right: 8),
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(g.name),
                              subtitle: Text(g.isAdult
                                  ? 'Acompanhante adulto'
                                  : (_excludeChildren
                                      ? 'Criança · não será cobrada'
                                      : 'Criança')),
                              value: _guests.contains(g.id),
                              onChanged: (v) => setState(() {
                                    if (v == true) {
                                      _guests.add(g.id);
                                    } else {
                                      _guests.remove(g.id);
                                    }
                                  }))),
                          if (selected ||
                              guestCount > 0 ||
                              p.guests.isNotEmpty) ...[
                            _ExtraCount(
                                label: 'Adultos extras',
                                count: _extraAdults[p.id] ?? 0,
                                onChanged: (n) =>
                                    setState(() => _extraAdults[p.id] = n)),
                            _ExtraCount(
                                label: _excludeChildren
                                    ? 'Crianças extras · grátis'
                                    : 'Crianças extras',
                                count: _extraChildren[p.id] ?? 0,
                                onChanged: (n) =>
                                    setState(() => _extraChildren[p.id] = n)),
                            const SizedBox(height: 6),
                          ],
                        ]));
              }),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                    child: ActionBtn(
                        label: 'Criar cobrança',
                        icon: Icons.add_circle_outline,
                        color: dark ? AppColors.onDark : AppColors.slate900,
                        foregroundColor:
                            dark ? AppColors.slate900 : AppColors.onDark,
                        loading: _saving,
                        onTap: _saving ? null : _save)),
                const SizedBox(width: 8),
                OutlineBtn(
                    label: 'Cancelar',
                    isDark: dark,
                    padH: 16,
                    onTap: () => Navigator.pop(context))
              ]),
            ]));
  }
}

class _ExtraCount extends StatelessWidget {
  const _ExtraCount(
      {required this.label, required this.count, required this.onChanged});
  final String label;
  final int count;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: Row(children: [
        Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
        IconButton(
            tooltip: 'Remover $label',
            onPressed: count > 0 ? () => onChanged(count - 1) : null,
            icon: const Icon(Icons.remove_circle_outline, size: 20)),
        SizedBox(
            width: 32,
            child: Text('$count', textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium)),
        IconButton(
            tooltip: 'Adicionar $label',
            onPressed: count < 100 ? () => onChanged(count + 1) : null,
            icon: const Icon(Icons.add_circle_outline, size: 20)),
      ]));
}
