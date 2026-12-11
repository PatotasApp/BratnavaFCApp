import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

class GroupJoinRequestsCard extends ConsumerStatefulWidget {
  const GroupJoinRequestsCard({super.key, required this.groupId, this.onApproved});
  final String groupId;
  final VoidCallback? onApproved;
  @override
  ConsumerState<GroupJoinRequestsCard> createState() =>
      _GroupJoinRequestsCardState();
}

class _GroupJoinRequestsCardState extends ConsumerState<GroupJoinRequestsCard> {
  List<dynamic>? requests;
  String? error;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final response = await ref
          .read(dioProvider)
          .get('/api/group-join-requests/group/${widget.groupId}');
      if (mounted)
        setState(() {
          requests = response.data as List;
          error = null;
        });
    } catch (_) {
      if (mounted)
        setState(() => error = 'Não foi possível carregar as solicitações.');
    }
  }

  Future<void> decide(Map request, bool approve) async {
    var memberType = 1;
    if (approve) {
      final selected = await showDialog<int>(
          context: context,
          builder: (context) => StatefulBuilder(
              builder: (context, setDialogState) => AlertDialog(
                    title: Text('Aprovar ${request['name']}'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      RadioListTile<int>(
                          title: const Text('Mensalista'),
                          value: 1,
                          groupValue: memberType,
                          onChanged: (value) =>
                              setDialogState(() => memberType = value!)),
                      RadioListTile<int>(
                          title: const Text('Convidado'),
                          value: 2,
                          groupValue: memberType,
                          onChanged: (value) =>
                              setDialogState(() => memberType = value!)),
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancelar')),
                      FilledButton(
                          onPressed: () => Navigator.pop(context, memberType),
                          child: const Text('Aprovar'))
                    ],
                  )));
      if (selected == null) return;
      memberType = selected;
    }
    setState(() => busy = true);
    try {
      await ref.read(dioProvider).post(
          '/api/group-join-requests/group/${widget.groupId}/${request['id']}/${approve ? 'approve' : 'reject'}',
          data: approve ? {'memberType': memberType} : null);
      await load();
      if (approve && mounted) widget.onApproved?.call();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Não foi possível concluir a solicitação.')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Solicitações de entrada',
                style: Theme.of(context).textTheme.titleMedium),
            if (error != null)
              TextButton(onPressed: load, child: Text(error!))
            else if (requests == null)
              const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator()))
            else if (requests!.isEmpty)
              const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Nenhuma solicitação pendente.'))
            else
              ...requests!.map((value) {
                final r = value as Map;
                final created =
                    DateTime.tryParse(r['createDate']?.toString() ?? '')
                        ?.toLocal();
                return ListTile(
                  title: Text(r['name']?.toString() ?? ''),
                  subtitle: Text(
                      '@${r['userName'] ?? ''}${created == null ? '' : ' · ${MaterialLocalizations.of(context).formatShortDate(created)}'}'),
                  trailing: Wrap(spacing: 4, children: [
                    IconButton(
                        tooltip: 'Recusar',
                        onPressed: busy ? null : () => decide(r, false),
                        icon: const Icon(Icons.close)),
                    IconButton(
                        tooltip: 'Aceitar',
                        onPressed: busy ? null : () => decide(r, true),
                        icon: const Icon(Icons.check_circle_outline))
                  ]),
                );
              }),
          ])));
}
