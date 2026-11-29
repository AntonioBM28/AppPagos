import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_tokens.dart';

/// Pasos para vincular Google Authenticator: escanear el QR desde otro dispositivo, o en el mismo
/// celular abrir Google Authenticator con el enlace otpauth:// o capturar la clave a mano.
class VincularAutenticador extends StatelessWidget {
  const VincularAutenticador({required this.otpauthUri, required this.claveManual, super.key});

  final String otpauthUri;
  final String claveManual;

  Future<void> _abrirEnAutenticador(BuildContext context) async {
    final abierto = await launchUrl(Uri.parse(otpauthUri), mode: LaunchMode.externalApplication)
        .catchError((Object _) => false);
    if (!abierto && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se encontró Google Authenticator. Instálalo o captura la clave a mano.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Paso(numero: 1, texto: 'Instala Google Authenticator en tu celular (Play Store o App Store).'),
            const _Paso(numero: 2, texto: 'En Google Authenticator toca "+" y escanea este código QR:'),
            const SizedBox(height: AppSpacing.sm),
            Center(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                // El QR siempre sobre fondo blanco para que la camara lo lea, tambien en modo oscuro
                color: Colors.white,
                child: QrImageView(
                  data: otpauthUri,
                  size: 200,
                  backgroundColor: Colors.white,
                  semanticsLabel: 'Código QR para vincular Google Authenticator',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '¿Estás en el mismo celular? Ábrelo directamente o captura la clave:',
              style: tema.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            OutlinedButton.icon(
              onPressed: () => _abrirEnAutenticador(context),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Abrir en Google Authenticator'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
              decoration: BoxDecoration(
                color: tema.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      claveManual,
                      style: tema.textTheme.titleMedium?.copyWith(fontFamily: 'monospace', letterSpacing: 1),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copiar clave',
                    icon: const Icon(Icons.copy),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: claveManual.replaceAll(' ', '')));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Clave copiada')));
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const _Paso(numero: 3, texto: 'Escribe abajo el código de 6 dígitos que aparece en Google Authenticator.'),
          ],
        ),
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  const _Paso({required this.numero, required this.texto});

  final int numero;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: colores.primary,
            child: Text('$numero', style: TextStyle(color: colores.onPrimary, fontSize: 12)),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(texto)),
        ],
      ),
    );
  }
}
