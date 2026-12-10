part of 'chat_conversacion_page.dart';

class _ChatConexionBanner extends StatelessWidget {
  const _ChatConexionBanner({required this.chat, required this.onConectar});

  final ChatCercano chat;
  final VoidCallback onConectar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estado = chat.estado;
    final descripcion = switch (estado) {
      EstadoChatCercano.inactivo =>
        chat.aviso ??
            'Los mensajes pendientes quedan guardados en este teléfono.',
      EstadoChatCercano.buscando =>
        'Toca «Conectar cerca» también en el otro teléfono.',
      EstadoChatCercano.verificar =>
        'Comprueba que ambos teléfonos muestran el código ${chat.codigo}.',
      EstadoChatCercano.conectando => 'Verificando el otro teléfono…',
      EstadoChatCercano.conectado => 'Conexión cercana activa',
    };
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      color: theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: Column(
          spacing: 4,
          children: [
            AnimatedSwitcher(
              duration: AgroVidaMotion.duration(context, AgroVidaMotion.state),
              child: AgroVidaBadge(
                key: ValueKey(descripcion),
                label: descripcion,
                icon: estado == EstadoChatCercano.conectado
                    ? Icons.link_rounded
                    : Icons.sensors,
                tone: estado == EstadoChatCercano.conectado
                    ? AgroVidaBadgeTone.success
                    : estado == EstadoChatCercano.inactivo
                    ? AgroVidaBadgeTone.neutral
                    : AgroVidaBadgeTone.warning,
              ),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                if (estado == EstadoChatCercano.inactivo)
                  TextButton.icon(
                    onPressed: onConectar,
                    icon: const Icon(Icons.sensors),
                    label: const Text('Conectar cerca'),
                  )
                else if (estado == EstadoChatCercano.verificar) ...[
                  TextButton(
                    onPressed: () => chat.verificar(false),
                    child: const Text('Rechazar'),
                  ),
                  FilledButton(
                    onPressed: () => chat.verificar(true),
                    child: const Text('Coincide'),
                  ),
                ] else
                  TextButton(
                    onPressed: chat.detener,
                    child: Text(
                      estado == EstadoChatCercano.conectado
                          ? 'Desconectar'
                          : 'Cancelar conexión',
                    ),
                  ),
                if (estado == EstadoChatCercano.inactivo &&
                    chat.requierePermisos)
                  TextButton(
                    onPressed: Geolocator.openAppSettings,
                    child: const Text('Abrir permisos'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
