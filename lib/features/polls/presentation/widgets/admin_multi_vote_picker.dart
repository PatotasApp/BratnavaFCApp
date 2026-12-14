import 'package:flutter/material.dart';

import '../../domain/entities/poll_detail.dart';
import 'poll_option_image.dart';

/// Exibe todas as escolhas e só substitui o voto após confirmação explícita.
class AdminMultiVotePicker extends StatelessWidget {
  const AdminMultiVotePicker({
    super.key,
    required this.options,
    required this.selectedIds,
    required this.onSave,
    required this.enabled,
  });

  final List<PollOption> options;
  final List<String> selectedIds;
  final ValueChanged<List<String>> onSave;
  final bool enabled;

  Future<void> _edit(BuildContext context) async {
    final selected = selectedIds.toSet();
    final result = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Opções selecionadas'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final option in options)
                    CheckboxListTile(
                      title: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(option.text),
                          for (final image in option.images)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: GestureDetector(
                                onTap: () => showDialog<void>(
                                  context: context,
                                  builder: (_) => PollImageViewer(images: [image]),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: PollOptionImage(
                                    source: image,
                                    height: 100,
                                    width: double.infinity,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      value: selected.contains(option.id),
                      onChanged: (checked) => setDialogState(() {
                        if (checked == true) {
                          selected.add(option.id);
                        } else {
                          selected.remove(option.id);
                        }
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar')),
            TextButton(
              onPressed: () => Navigator.pop(
                  dialogContext,
                  options
                      .where((option) => selected.contains(option.id))
                      .map((option) => option.id)
                      .toList()),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (result != null) onSave(result);
  }

  @override
  Widget build(BuildContext context) {
    final names = options
        .where((option) => selectedIds.contains(option.id))
        .map((option) => option.text)
        .toList();
    return TextButton(
      onPressed: enabled ? () => _edit(context) : null,
      style: TextButton.styleFrom(
        backgroundColor:
            Theme.of(context).colorScheme.primary.withValues(alpha: .14),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        minimumSize: const Size(0, 36),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text(names.isEmpty ? 'Selecionar' : names.join(', '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}
