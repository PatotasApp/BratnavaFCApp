import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/poll_detail.dart';
import 'poll_option_image.dart';

class AdminResponseRow extends StatelessWidget {
  const AdminResponseRow(
      {super.key,
      required this.name,
      required this.onHistory,
      required this.isDark,
      required this.control});
  final String name;
  final VoidCallback onHistory;
  final bool isDark;
  final Widget control;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            color: isDark ? AppColors.slate900 : AppColors.onDark,
            borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.green500.withValues(alpha: .14),
              child: Text(
                  name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
                  style: const TextStyle(
                      color: AppColors.green500,
                      fontSize: 12,
                      fontWeight: FontWeight.w700))),
          const SizedBox(width: 9),
          Expanded(
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color:
                          isDark ? AppColors.slate200 : AppColors.slate700))),
          IconButton(
              onPressed: onHistory,
              tooltip: 'Ver histórico de ações',
              constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                  backgroundColor: Colors.transparent, side: BorderSide.none),
              icon: Icon(Icons.history_rounded,
                  size: 19,
                  color: isDark ? AppColors.slate400 : AppColors.slate500)),
          Flexible(child: control),
        ]),
      );
}

class AdminSingleVotePicker extends StatelessWidget {
  const AdminSingleVotePicker(
      {super.key,
      required this.options,
      required this.selectedId,
      required this.enabled,
      required this.onSelected,
      this.event = false});
  final List<PollOption> options;
  final String? selectedId;
  final bool enabled;
  final ValueChanged<String> onSelected;
  final bool event;
  @override
  Widget build(BuildContext context) {
    final matches = options.where((o) => o.id == selectedId);
    final label = matches.isEmpty ? 'Sem resposta' : matches.first.text;
    final normalized = label.toLowerCase().trim();
    final color = event && normalized == 'não'
        ? Colors.redAccent
        : selectedId == null
            ? Colors.grey
            : AppColors.green500;
    return PopupMenuButton<String>(
      enabled: enabled,
      tooltip: 'Alterar resposta',
      onSelected: onSelected,
      itemBuilder: (_) => options
          .map((o) => PopupMenuItem<String>(
              value: o.id,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final image in o.images) ...[
                  ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: PollOptionImage(
                          source: image, width: 40, height: 40)),
                  const SizedBox(width: 8),
                ],
                Flexible(child: Text(o.text)),
              ])))
          .toList(),
      child: Container(
        constraints: const BoxConstraints(minHeight: 36, maxWidth: 145),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
            color: color.withValues(alpha: .14),
            borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w700,
                      fontSize: 12))),
          const SizedBox(width: 3),
          Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: color)
        ]),
      ),
    );
  }
}
