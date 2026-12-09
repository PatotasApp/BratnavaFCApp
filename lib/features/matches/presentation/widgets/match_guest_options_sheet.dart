import 'package:flutter/material.dart';

enum MatchGuestChoice { existing, newGuest }

class MatchGuestOptionsSheet extends StatelessWidget {
  const MatchGuestOptionsSheet({super.key, required this.canChooseExisting});

  final bool canChooseExisting;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Chamar convidados',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.people_outline_rounded),
            title: const Text('Escolher cadastrado'),
            subtitle: const Text('Selecionar alguém que já está na patota'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: canChooseExisting
                ? () => Navigator.pop(context, MatchGuestChoice.existing)
                : null,
          ),
          ListTile(
            leading: const Icon(Icons.person_add_alt_1_outlined),
            title: const Text('Adicionar novo convidado'),
            subtitle: const Text('Cadastrar e incluir nesta partida'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.pop(context, MatchGuestChoice.newGuest),
          ),
        ],
      ),
    ),
  );
}
