import 'package:flutter/material.dart';

class PasswordRecoveryPage extends StatefulWidget {
  const PasswordRecoveryPage({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<PasswordRecoveryPage> createState() => _PasswordRecoveryPageState();
}

class _PasswordRecoveryPageState extends State<PasswordRecoveryPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  bool _showBackendNotice = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recuperar contraseña'),
        leading: IconButton(
          tooltip: 'Volver',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: colors.outlineVariant),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.mail_outline_rounded, color: colors.primary),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Restablece tu acceso',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 7),
            Text(
              'Escribe tu correo para solicitar un enlace de recuperación.',
              style: TextStyle(color: colors.onSurfaceVariant, height: 1.4),
            ),
            const SizedBox(height: 22),
            Form(
              key: _formKey,
              child: TextFormField(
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
                  if (email.isEmpty) return 'Ingrese su correo electrónico.';
                  final separator = email.indexOf('@');
                  if (separator <= 0 || separator == email.length - 1) {
                    return 'Ingrese un correo electrónico válido.';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _requestRecovery(),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _requestRecovery,
                child: const Text('Enviar enlace'),
              ),
            ),
            if (_showBackendNotice) ...[
              const SizedBox(height: 14),
              Container(
                key: const ValueKey('recovery-backend-notice'),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: colors.tertiaryContainer.withValues(alpha: 0.60),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, color: colors.tertiary),
                    const SizedBox(width: 9),
                    const Expanded(
                      child: Text(
                        'La pantalla está lista. El envío del enlace se activará cuando el backend proporcione el servicio de recuperación.',
                        style: TextStyle(height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Volver a iniciar sesión'),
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
