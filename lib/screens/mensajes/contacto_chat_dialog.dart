import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/chat_local.dart';

Future<ContactoChat?> pedirContactoChat(
  BuildContext context, {
  required ContactoChat cuenta,
}) => showDialog<ContactoChat>(
  context: context,
  builder: (_) => _ContactoChatDialog(cuenta: cuenta),
);

class _ContactoChatDialog extends StatefulWidget {
  const _ContactoChatDialog({required this.cuenta});

  final ContactoChat cuenta;

  @override
  State<_ContactoChatDialog> createState() => _ContactoChatDialogState();
}

class _ContactoChatDialogState extends State<_ContactoChatDialog> {
  final _form = GlobalKey<FormState>();
  final _codigo = TextEditingController();
  String? _aviso;

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nueva conversación'),
    content: SingleChildScrollView(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            const Text(
              'Pega el código que copió la otra persona desde Mensajes.',
            ),
            TextFormField(
              controller: _codigo,
              decoration: const InputDecoration(
                labelText: 'Código de contacto',
              ),
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _abrir(),
              validator: (valor) {
                final contacto = ContactoChat.desdeCodigo(valor ?? '');
                if (contacto == null) {
                  return 'Pega un código de contacto de AgroVida.';
                }
                if (contacto.publicId == widget.cuenta.publicId) {
                  return 'Pide el código a otra persona.';
                }
                return null;
              },
            ),
            TextButton.icon(
              onPressed: _copiar,
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Copiar mi código'),
            ),
            if (_aviso != null) Text(_aviso!),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _abrir, child: const Text('Abrir conversación')),
    ],
  );

  void _abrir() {
    if (_form.currentState!.validate()) {
      Navigator.pop(context, ContactoChat.desdeCodigo(_codigo.text));
    }
  }

  Future<void> _copiar() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.cuenta.codigo));
      if (mounted) setState(() => _aviso = 'Código copiado.');
    } on PlatformException {
      if (mounted) setState(() => _aviso = 'No se pudo copiar el código.');
    }
  }
}
