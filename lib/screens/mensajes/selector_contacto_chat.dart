import 'package:flutter/material.dart';

import '../../models/chat_local.dart';
import 'contacto_chat_dialog.dart';

enum _Opcion { codigo }

Future<ContactoChat?> elegirContactoChat(
  BuildContext context, {
  required ContactoChat cuenta,
  required Future<List<ContactoChat>?> Function() leer,
  Future<String?> Function()? actualizar,
}) async {
  final eleccion = await showDialog<Object>(
    context: context,
    builder: (_) => _SelectorContactoChat(leer: leer, actualizar: actualizar),
  );
  if (eleccion is ContactoChat) return eleccion;
  if (eleccion == _Opcion.codigo && context.mounted) {
    return pedirContactoChat(context, cuenta: cuenta);
  }
  return null;
}

class _SelectorContactoChat extends StatefulWidget {
  const _SelectorContactoChat({required this.leer, this.actualizar});

  final Future<List<ContactoChat>?> Function() leer;
  final Future<String?> Function()? actualizar;

  @override
  State<_SelectorContactoChat> createState() => _SelectorContactoChatState();
}

class _SelectorContactoChatState extends State<_SelectorContactoChat> {
  List<ContactoChat>? _contactos;
  String _filtro = '';
  String? _aviso;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar({bool desdeServidor = false}) async {
    final actualizar = desdeServidor ? widget.actualizar : null;
    if (actualizar != null) {
      setState(() {
        _cargando = true;
        _aviso = null;
      });
    }
    String? aviso;
    var contactos = _contactos;
    try {
      if (actualizar != null) aviso = await actualizar();
      contactos = await widget.leer();
    } on Exception {
      aviso = 'No se pudieron cargar los contactos.';
    }
    if (!mounted) return;
    setState(() {
      _contactos = contactos;
      _aviso = aviso;
      _cargando = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final contactos = _contactos;
    final visibles = contactos
        ?.where((contacto) => contacto.nombre.toLowerCase().contains(_filtro))
        .toList(growable: false);
    final media = MediaQuery.of(context);
    final altura = ((media.size.height - media.viewInsets.bottom) * .38)
        .clamp(0.0, 330.0)
        .toDouble();

    return AlertDialog(
      title: const Text('Nueva conversación'),
      content: SizedBox(
        width: 400,
        height: altura,
        child: Column(
          children: [
            TextField(
              onChanged: (valor) =>
                  setState(() => _filtro = valor.trim().toLowerCase()),
              decoration: const InputDecoration(
                hintText: 'Buscar por nombre',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            if (_cargando) const LinearProgressIndicator(),
            Expanded(
              child: visibles != null && visibles.isNotEmpty
                  ? ListView.builder(
                      itemCount: visibles.length,
                      itemBuilder: (context, index) {
                        final contacto = visibles[index];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                          title: Text(contacto.nombre),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.pop(context, contacto),
                        );
                      },
                    )
                  : Center(
                      child: Text(
                        _aviso ??
                            (_cargando
                                ? 'Cargando contactos…'
                                : contactos == null
                                ? 'Todavía no hay contactos sincronizados.'
                                : contactos.isEmpty
                                ? 'No tienes contactos disponibles.'
                                : 'No hay coincidencias.'),
                        textAlign: TextAlign.center,
                      ),
                    ),
            ),
            if (_aviso case final aviso? when visibles?.isNotEmpty ?? false)
              Text(aviso, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, _Opcion.codigo),
          child: const Text('Usar código'),
        ),
        if (widget.actualizar != null)
          TextButton(
            onPressed: _cargando ? null : () => _cargar(desdeServidor: true),
            child: const Text('Actualizar'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}
