import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/chat_local_repository.dart';
import '../../models/chat_local.dart';
import '../../models/chat_parcela.dart';
import '../../models/grupo_chat_parcela.dart';
import '../../state/chat_cercano.dart';
import '../../state/chat_grupo_cercano.dart';
import '../../state/chat_parcelas_sync.dart';
import '../../theme/agrovida_format.dart';
import '../../theme/agrovida_motion.dart';
import '../../widgets/agrovida_badge.dart';

part 'chat_conexion_banner.dart';
part 'chat_grupo_parcela_page.dart';

class ChatConversacionPage extends StatefulWidget {
  const ChatConversacionPage({
    super.key,
    required this.cuenta,
    required this.contacto,
    required this.mensajes,
    required this.repository,
  });

  final ContactoChat cuenta;
  final ContactoChat contacto;
  final List<MensajeChat> mensajes;
  final ChatLocalRepository repository;

  @override
  State<ChatConversacionPage> createState() => _ChatConversacionPageState();
}

class _ChatConversacionPageState extends State<ChatConversacionPage> {
  final _texto = TextEditingController();
  late final _chat = ChatCercano(
    cuenta: widget.cuenta,
    contacto: widget.contacto,
    historial: widget.mensajes,
    repository: widget.repository,
  );
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _texto.dispose();
    _chat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.contacto.nombre)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _chat,
        builder: (context, _) {
          final mensajes = _chat.mensajes;
          return Column(
            children: [
              _ChatConexionBanner(chat: _chat, onConectar: _chat.iniciar),
              Expanded(
                child: mensajes.isEmpty
                    ? const Center(child: Text('Todavía no hay mensajes'))
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: mensajes.length,
                        itemBuilder: (context, index) {
                          final mensaje = mensajes[mensajes.length - index - 1];
                          return _MensajeBurbuja(
                            texto: mensaje.texto,
                            creadoEn: mensaje.creadoEn,
                            propio: mensaje.esPropio(widget.cuenta.publicId),
                            confirmacion: mensaje.entregado
                                ? 'Entregado'
                                : 'Pendiente',
                          );
                        },
                      ),
              ),
              if (_error case final String error)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              _EscribirMensaje(
                texto: _texto,
                guardando: _guardando,
                onEnviar: _guardar,
              ),
            ],
          );
        },
      ),
    ),
  );

  Future<void> _guardar() async {
    if (_guardando || _texto.text.trim().isEmpty) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await _chat.guardar(_texto.text);
      if (!mounted) return;
      _texto.clear();
    } on ArgumentError catch (error) {
      if (mounted) setState(() => _error = error.message.toString());
    } on Exception {
      if (mounted) {
        setState(
          () => _error = 'No se pudo guardar el mensaje. Inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }
}

class _EscribirMensaje extends StatelessWidget {
  const _EscribirMensaje({
    required this.texto,
    required this.guardando,
    required this.onEnviar,
    this.habilitado = true,
  });

  final TextEditingController texto;
  final bool guardando;
  final VoidCallback onEnviar;
  final bool habilitado;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: texto,
            enabled: habilitado,
            readOnly: guardando,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 4,
            minLines: 1,
            maxLength: MensajeChat.maximoCaracteres,
            decoration: const InputDecoration(
              hintText: 'Escribe un mensaje',
              counterText: '',
            ),
          ),
        ),
        const SizedBox(width: 8),
        ValueListenableBuilder(
          valueListenable: texto,
          builder: (context, valor, _) => IconButton.filled(
            tooltip: 'Enviar mensaje',
            icon: guardando
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_rounded),
            onPressed: !habilitado || guardando || valor.text.trim().isEmpty
                ? null
                : onEnviar,
          ),
        ),
      ],
    ),
  );
}

class _MensajeBurbuja extends StatelessWidget {
  const _MensajeBurbuja({
    required this.texto,
    required this.creadoEn,
    required this.propio,
    this.autor,
    this.confirmacion,
  });

  final String texto;
  final DateTime creadoEn;
  final bool propio;
  final String? autor;
  final String? confirmacion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hora = AgroVidaFormat.hora(creadoEn);
    final estado = propio && confirmacion != null
        ? '$hora · $confirmacion'
        : hora;
    return AgroVidaEntrance(
      child: Align(
        alignment: propio ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
          ),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: propio
                ? theme.colorScheme.primaryContainer
                : theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(propio ? 16 : 5),
              bottomRight: Radius.circular(propio ? 5 : 16),
            ),
          ),
          child: Column(
            crossAxisAlignment: propio
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              if (autor case final nombre?)
                Text(nombre, style: theme.textTheme.labelMedium),
              SelectableText(texto),
              const SizedBox(height: 4),
              Text(estado, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
