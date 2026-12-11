part of '../terreno_detalle_page.dart';

class _EvidenciaPreview extends StatelessWidget {
  const _EvidenciaPreview({required this.ruta});

  final String ruta;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.file(
        File(ruta),
        height: 96,
        width: 128,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          height: 76,
          width: 128,
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: const Text('Foto no disponible', textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

class _ObservacionEmpty extends StatelessWidget {
  const _ObservacionEmpty({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          children: [
            Icon(icon, size: 44, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (actionLabel case final etiqueta?) ...[
              const SizedBox(height: 16),
              FilledButton.tonal(onPressed: onAction, child: Text(etiqueta)),
            ],
          ],
        ),
      ),
    );
  }
}
