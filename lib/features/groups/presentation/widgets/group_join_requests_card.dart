import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/share/share_links.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_input_utils.dart';
import '../../../../shared/presentation/widgets/prototype_ui.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../discovery/data/discovery_datasource.dart';

class GroupJoinRequestsCard extends ConsumerStatefulWidget {
  const GroupJoinRequestsCard(
      {super.key, required this.groupId, this.onApproved});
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
  bool codeLoading = false;
  bool rotating = false;
  String? code;
  String? codeError;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant GroupJoinRequestsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.groupId != widget.groupId) {
      requests = null;
      error = null;
      code = null;
      codeError = null;
      load();
    }
  }

  Future<void> loadCode() async {
    final groupId = widget.groupId;
    setState(() {
      codeLoading = true;
      codeError = null;
    });
    try {
      final profile =
          await DiscoveryDataSource(ref.read(dioProvider)).group(groupId);
      if (mounted && widget.groupId == groupId)
        setState(() => code = profile.code);
    } catch (_) {
      if (mounted && widget.groupId == groupId) {
        setState(() => codeError = 'Não foi possível carregar o código.');
      }
    } finally {
      if (mounted && widget.groupId == groupId)
        setState(() => codeLoading = false);
    }
  }

  Future<void> rotateCode() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gerar novo código?'),
        content: const Text(
            'O código e os links anteriores deixarão de funcionar para novos pedidos. As solicitações já enviadas continuarão disponíveis.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Gerar novo código')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final groupId = widget.groupId;
    setState(() => rotating = true);
    try {
      final next = await DiscoveryDataSource(ref.read(dioProvider))
          .regenerateCode(groupId);
      if (!mounted || widget.groupId != groupId) return;
      setState(() => code = next);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Novo código gerado.')));
    } catch (_) {
      if (mounted && widget.groupId == groupId) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Não foi possível gerar outro código.')));
      }
    } finally {
      if (mounted && widget.groupId == groupId)
        setState(() => rotating = false);
    }
  }

  Future<void> load() async {
    final groupId = widget.groupId;
    try {
      final response = await ref
          .read(dioProvider)
          .get('/api/group-join-requests/group/$groupId');
      if (mounted && widget.groupId == groupId)
        setState(() {
          requests = response.data as List;
          error = null;
        });
    } catch (_) {
      if (mounted && widget.groupId == groupId)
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
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: ValueKey(widget.groupId),
        title: Row(children: [
          Expanded(
              child: Text('Acesso à patota',
                  style: Theme.of(context).textTheme.titleMedium)),
          if (requests != null && requests!.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(20)),
              child: Text('${requests!.length}',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700)),
            ),
        ]),
        onExpansionChanged: (value) {
          if (value) loadCode();
        },
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Divider(),
            Text('Código da patota',
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            if (codeLoading)
              const Center(
                  child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator()))
            else if (codeError != null)
              TextButton(
                  onPressed: loadCode,
                  child: Text('$codeError Toque para tentar novamente.'))
            else if (code != null) ...[
              Container(
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                decoration: BoxDecoration(
                    color:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Expanded(
                      child: Text(code!,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 2))),
                  IconButton(
                      tooltip: 'Copiar código',
                      onPressed: rotating
                          ? null
                          : () async {
                              await Clipboard.setData(
                                  ClipboardData(text: code!));
                              if (context.mounted)
                                ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text('Código copiado.')));
                            },
                      icon: const Icon(Icons.copy_rounded)),
                  IconButton(
                      tooltip: 'Gerar novo código',
                      onPressed: rotating ? null : rotateCode,
                      icon: rotating
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.refresh_rounded)),
                ]),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: rotating
                    ? null
                    : () {
                        final url =
                            '${ShareLinks.baseUrl}/entrar/${Uri.encodeComponent(code!)}';
                        shareLink(context, url,
                            text:
                                'Solicite entrada na patota pelo PatotasApp. Código: $code');
                      },
                icon: const Icon(Icons.share_outlined),
                label: const Text('Compartilhar link de entrada'),
              ),
            ],
            const SizedBox(height: 12),
            const Divider(),
            Text('Solicitações de entrada',
                style: Theme.of(context).textTheme.titleSmall),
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
                final createdLabel = created == null
                    ? ''
                    : ' · ${formatBrazilianDate(created)} ${created.hour.toString().padLeft(2, '0')}:${created.minute.toString().padLeft(2, '0')}';
                return ListTile(
                  title: Text(r['name']?.toString() ?? ''),
                  subtitle: Text('@${r['userName'] ?? ''}$createdLabel'),
                  trailing: Wrap(spacing: 4, children: [
                    _RequestActionButton(
                        tooltip: 'Recusar',
                        onPressed: busy ? null : () => decide(r, false),
                        icon: Icons.close),
                    _RequestActionButton(
                        tooltip: 'Aceitar',
                        onPressed: busy ? null : () => decide(r, true),
                        icon: Icons.check)
                  ]),
                );
              }),
          ]),
        ],
      ));
}

class _RequestActionButton extends StatelessWidget {
  const _RequestActionButton(
      {required this.tooltip, required this.icon, required this.onPressed});

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: tooltip,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(PrototypeLayout.controlRadius),
          child: Opacity(
            opacity: onPressed == null ? 0.4 : 1,
            child: Container(
              width: PrototypeLayout.minimumTouchTarget,
              height: PrototypeLayout.minimumTouchTarget,
              decoration: BoxDecoration(
                color: isDark ? AppColors.slate900 : AppColors.lightCard,
                borderRadius:
                    BorderRadius.circular(PrototypeLayout.controlRadius),
                border: Border.all(
                    color: isDark ? AppColors.slate700 : AppColors.lightBorder),
              ),
              child: Icon(icon,
                  size: 15,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary),
            ),
          ),
        ),
      ),
    );
  }
}
