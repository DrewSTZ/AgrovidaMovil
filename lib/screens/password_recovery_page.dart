import 'package:flutter/material.dart';

import '../theme/agrovida_motion.dart';

class PasswordRecoveryPage extends StatefulWidget {
  const PasswordRecoveryPage({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<PasswordRecoveryPage> createState() => _PasswordRecoveryPageState();
}

class _PasswordRecoveryPageState extends State<PasswordRecoveryPage> {
  final _formKey = GlobalKey<FormState>();
  late final _emailController = TextEditingController(
    text: widget.initialEmail,
  );
  bool _showBackendNotice = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recuperar contraseña'),
        leading: IconButton(
          tooltip: 'Volver',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: SafeArea(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: AgroVidaEntrance(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 14,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: CircleAvatar(
                                radius: 25,
                                backgroundColor: colors.primaryContainer,
                                foregroundColor: colors.onPrimaryContainer,
                                child: const Icon(Icons.mail_outline_rounded),
                              ),
                            ),
                            Text(
                              'Restablece tu acceso',
                              style: theme.textTheme.headlineSmall,
                            ),
                            const Text(
                              'Escribe tu correo registrado para solicitar un enlace de recuperación.',
                            ),
                            TextFormField(
                              key: const ValueKey('recovery-email'),
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.email],
                              autocorrect: false,
                              decoration: const InputDecoration(
                                labelText: 'Correo electrónico',
                                hintText: 'nombre@finca.com',
                                prefixIcon: Icon(Icons.mail_outline_rounded),
                              ),
                              validator: (value) {
                                final email = value?.trim() ?? '';
                                if (email.isEmpty) {
                                  return 'Ingrese su correo electrónico.';
                                }
                                final separator = email.indexOf('@');
                                if (separator <= 0 ||
                                    separator == email.length - 1) {
                                  return 'Ingrese un correo electrónico válido.';
                                }
                                return null;
                              },
                              onFieldSubmitted: (_) => _requestRecovery(),
                            ),
                            FilledButton.icon(
                              onPressed: _requestRecovery,
                              icon: const Icon(Icons.send_outlined),
                              label: const Text('Enviar enlace'),
                            ),
                            AnimatedSwitcher(
                              duration: AgroVidaMotion.duration(
                                context,
                                AgroVidaMotion.state,
                              ),
                              child: _showBackendNotice
                                  ? DecoratedBox(
                                      key: const ValueKey(
                                        'recovery-backend-notice',
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.tertiaryContainer,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Text(
                                          'La recuperación estará disponible cuando se habilite el servicio.',
                                          style: TextStyle(
                                            color: colors.onTertiaryContainer,
                                          ),
                                        ),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Volver a iniciar sesión'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _requestRecovery() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _showBackendNotice = true);
  }
}
