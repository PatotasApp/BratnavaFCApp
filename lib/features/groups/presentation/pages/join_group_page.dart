import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

class JoinGroupPage extends ConsumerStatefulWidget {
  const JoinGroupPage({super.key, this.initialCode = ''});
  final String initialCode;
  @override
  ConsumerState<JoinGroupPage> createState() => _JoinGroupPageState();
}

class _JoinGroupPageState extends ConsumerState<JoinGroupPage> {
  late final TextEditingController code;
  Map<String, dynamic>? group;
  bool loading = false;
  String? error;
  List<dynamic> pendingRequests = [];

  @override
  void initState() {
    super.initState();
    code = TextEditingController(text: widget.initialCode.toUpperCase());
    loadPending();
  }

  Future<void> loadPending() async {
    try {
      final response =
          await ref.read(dioProvider).get('/api/group-join-requests/mine');
      if (mounted) setState(() => pendingRequests = response.data as List);
    } catch (_) {
      if (mounted)
        setState(
            () => error = 'Não foi possível carregar seus pedidos pendentes.');
    }
  }

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> lookup() async {
    final value = code.text.trim().toUpperCase();
    if (value.length != 8) {
      setState(() => error = 'Digite os 8 caracteres do código.');
      return;
    }
    setState(() {
      loading = true;
      error = null;
      group = null;
    });
    try {
      final result = await ref
          .read(dioProvider)
          .post('/api/group-join-requests/lookup', data: {'code': value});
      if (mounted)
        setState(() => group = Map<String, dynamic>.from(result.data as Map));
    } on DioException catch (e) {
      if (mounted)
        setState(() => error =
            (e.response?.data is Map ? e.response?.data['message'] : null)
                    ?.toString() ??
                'Não foi possível consultar o código. Tente novamente.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> submit() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await ref.read(dioProvider).post(
          '/api/group-join-requests',
          data: {'code': code.text.trim().toUpperCase()});
      if (mounted)
        setState(() => group = {
              ...?group,
              'pendingRequestId': (result.data as Map)['id']
            });
      await loadPending();
    } on DioException catch (e) {
      if (mounted)
        setState(() => error =
            (e.response?.data is Map ? e.response?.data['message'] : null)
                    ?.toString() ??
                'Não foi possível enviar a solicitação.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> cancel([String? requestId]) async {
    final id = requestId ?? group?['pendingRequestId']?.toString();
    if (id == null) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await ref.read(dioProvider).post('/api/group-join-requests/$id/cancel');
      if (mounted && group?['pendingRequestId']?.toString() == id) {
        setState(() => group = {...?group, 'pendingRequestId': null});
      }
      await loadPending();
    } on DioException {
      if (mounted)
        setState(() => error = 'Não foi possível cancelar a solicitação.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = group?['pendingRequestId'] != null;
    final member = group?['alreadyMember'] == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Entrar em uma patota')),
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(20), children: [
        Text(
            'Digite o código de 8 caracteres compartilhado pelo administrador.',
            style: Theme.of(context).textTheme.bodyMedium),
        if (pendingRequests.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Solicitações pendentes',
              style: Theme.of(context).textTheme.titleMedium),
          ...pendingRequests.map((item) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.hourglass_empty),
                title: Text((item as Map)['groupName']?.toString() ?? ''),
                subtitle: const Text('Aguardando aprovação'),
                trailing: TextButton(
                  onPressed:
                      loading ? null : () => cancel(item['id']?.toString()),
                  child: const Text('Cancelar'),
                ),
              )),
        ],
        const SizedBox(height: 20),
        TextField(
            controller: code,
            enabled: !loading,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9]')),
              LengthLimitingTextInputFormatter(8)
            ],
            decoration: const InputDecoration(
                labelText: 'Código da patota',
                hintText: 'Ex.: ABCD2345',
                prefixIcon: Icon(Icons.tag)),
            onChanged: (_) => setState(() {
                  group = null;
                  error = null;
                })),
        if (error != null)
          Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(error!,
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 16),
        FilledButton(
            onPressed: loading ? null : lookup,
            child: Text(loading ? 'Aguarde...' : 'Continuar')),
        if (group != null) ...[
          const SizedBox(height: 24),
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(group!['name']?.toString() ?? '',
                            style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 8),
                        Text(member
                            ? 'Você já participa desta patota.'
                            : pending
                                ? 'Solicitação enviada. Aguarde a aprovação de um administrador.'
                                : 'Um administrador precisará aprovar sua solicitação.'),
                        if (!member) ...[
                          const SizedBox(height: 16),
                          pending
                              ? OutlinedButton(
                                  onPressed: loading ? null : () => cancel(),
                                  child: const Text('Cancelar solicitação'))
                              : FilledButton(
                                  onPressed: loading ? null : submit,
                                  child: const Text('Solicitar entrada'))
                        ],
                        if (member)
                          TextButton(
                              onPressed: () => context.go('/app/groups'),
                              child: const Text('Minhas patotas')),
                      ]))),
        ],
      ])),
    );
  }
}
