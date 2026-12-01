import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/imagen_servicio.dart';
import '../../../catalogo/domain/entities/producto.dart';
import '../../../clientes/domain/entities/cliente.dart';
import '../../../historial/domain/operacion.dart';

final _moneda = NumberFormat.currency(locale: 'es_MX', symbol: r'$');
final _hora = DateFormat('H:mm', 'es_MX');
final _diaMes = DateFormat("d 'de' MMM", 'es_MX');

/// "Hoy 10:30", "Ayer 18:05" o "20 de nov".
String fechaCorta(DateTime fecha, {DateTime? ahora}) {
  final hoy = DateUtils.dateOnly(ahora ?? DateTime.now());
  final dia = DateUtils.dateOnly(fecha);
  if (dia == hoy) return 'Hoy ${_hora.format(fecha)}';
  if (dia == hoy.subtract(const Duration(days: 1))) return 'Ayer ${_hora.format(fecha)}';
  return _diaMes.format(fecha);
}

String precioProducto(Producto p) => p.montoVariable ? 'Monto libre' : _moneda.format(p.precio);

// ====================================================================== Saldo

/// Tarjeta principal del cliente: saldo de sus cuentas activas, con opcion de ocultarlo,
/// y los atajos para comprar y ver sus compras.
class TarjetaSaldo extends StatelessWidget {
  const TarjetaSaldo({
    required this.cuentas,
    required this.saldoTotal,
    required this.visible,
    required this.onAlternarVisible,
    required this.onComprar,
    required this.onVerCompras,
    super.key,
  });

  final List<CuentaResumen> cuentas;
  final double saldoTotal;
  final bool visible;
  final VoidCallback onAlternarVisible;
  final VoidCallback onComprar;
  final VoidCallback onVerCompras;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    final activas = cuentas.where((cuenta) => cuenta.activa).toList();
    final detalleCuentas = switch (activas.length) {
      0 => 'No tienes cuentas activas',
      1 => 'Cuenta •••• ${_ultimos4(activas.single.numeroCuenta)}',
      final n => '$n cuentas activas',
    };
    final saldoTexto = _moneda.format(saldoTotal);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.primary, Color.lerp(c.primary, c.tertiary, 0.6)!],
        ),
        boxShadow: [BoxShadow(color: c.primary.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: Stack(
        children: [
          // Circulos decorativos: dan profundidad sin distraer del saldo
          Positioned(right: -40, top: -50, child: _Circulo(tamano: 170, color: c.onPrimary.withValues(alpha: 0.07))),
          Positioned(right: 50, bottom: -70, child: _Circulo(tamano: 140, color: c.onPrimary.withValues(alpha: 0.05))),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.account_balance_wallet_outlined, color: c.onPrimary, size: 20),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Saldo disponible',
                        style: tema.textTheme.titleSmall?.copyWith(color: c.onPrimary.withValues(alpha: 0.9)),
                      ),
                    ),
                    IconButton(
                      tooltip: visible ? 'Ocultar saldo' : 'Mostrar saldo',
                      onPressed: onAlternarVisible,
                      color: c.onPrimary,
                      icon: Icon(visible ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    ),
                  ],
                ),
                Semantics(
                  label: visible ? 'Saldo disponible $saldoTexto' : 'Saldo oculto',
                  excludeSemantics: true,
                  child: AnimatedSwitcher(
                    duration: AppDurations.media,
                    transitionBuilder: (hijo, animacion) => FadeTransition(opacity: animacion, child: hijo),
                    child: FittedBox(
                      key: ValueKey(visible),
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        visible ? saldoTexto : r'$ • • • • •',
                        style: tema.textTheme.displaySmall?.copyWith(
                          color: c.onPrimary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  detalleCuentas,
                  style: tema.textTheme.bodyMedium?.copyWith(color: c.onPrimary.withValues(alpha: 0.85)),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: c.onPrimary,
                          foregroundColor: c.primary,
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                        ),
                        onPressed: onComprar,
                        icon: const Icon(Icons.shopping_bag_outlined),
                        label: const Text('Comprar'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                          foregroundColor: c.onPrimary,
                          side: BorderSide(color: c.onPrimary.withValues(alpha: 0.6)),
                        ),
                        onPressed: onVerCompras,
                        icon: const Icon(Icons.receipt_long_outlined),
                        label: const Text('Mis compras', maxLines: 1, softWrap: false, overflow: TextOverflow.fade),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _ultimos4(String numero) => numero.length <= 4 ? numero : numero.substring(numero.length - 4);
}

class _Circulo extends StatelessWidget {
  const _Circulo({required this.tamano, required this.color});

  final double tamano;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: tamano,
    height: tamano,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

// ====================================================================== Accesos rapidos

class AccesoRapido {
  const AccesoRapido({required this.etiqueta, required this.icono, required this.onTap});

  final String etiqueta;
  final IconData icono;
  final VoidCallback onTap;
}

class AccesosRapidos extends StatelessWidget {
  const AccesosRapidos({required this.accesos, super.key});

  final List<AccesoRapido> accesos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final acceso in accesos)
          Expanded(
            child: Semantics(
              button: true,
              label: acceso.etiqueta,
              excludeSemantics: true,
              child: InkWell(
                onTap: acceso.onTap,
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm, horizontal: AppSpacing.xs),
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: tema.colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                        ),
                        child: Icon(acceso.icono, color: tema.colorScheme.onSecondaryContainer),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        acceso.etiqueta,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ====================================================================== Secciones

class TituloSeccion extends StatelessWidget {
  const TituloSeccion({required this.titulo, this.subtitulo, this.accion, this.onAccion, super.key});

  final String titulo;
  final String? subtitulo;
  final String? accion;
  final VoidCallback? onAccion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    // El subtitulo ocupa todo el ancho para no apretarse junto al boton en pantallas angostas
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(titulo, style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
              ),
            ),
            if (accion != null && onAccion != null) TextButton(onPressed: onAccion, child: Text(accion!)),
          ],
        ),
        if (subtitulo != null)
          Text(subtitulo!, style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

/// Error de una sola seccion: no tapa el resto del inicio.
class ErrorSeccion extends StatelessWidget {
  const ErrorSeccion({required this.mensaje, required this.onReintentar, super.key});

  final String mensaje;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Card(
      color: c.errorContainer.withValues(alpha: 0.5),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(Icons.cloud_off_outlined, color: c.onErrorContainer),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(mensaje, style: TextStyle(color: c.onErrorContainer)),
            ),
            TextButton(onPressed: onReintentar, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}

/// Bloque gris del esqueleto de carga.
class Esqueleto extends StatelessWidget {
  const Esqueleto({this.ancho, required this.alto, this.radio = AppRadius.md, super.key});

  final double? ancho;
  final double alto;
  final double radio;

  @override
  Widget build(BuildContext context) => Container(
    width: ancho,
    height: alto,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(radio),
    ),
  );
}

// ====================================================================== Mas solicitados

class TarjetaPopular extends StatelessWidget {
  const TarjetaPopular({required this.popular, required this.posicion, required this.onTap, super.key});

  final ProductoPopular popular;

  /// Lugar en el ranking (1, 2, 3...). Solo se muestra si el producto tiene compras.
  final int posicion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    final p = popular.producto;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                Container(
                  height: 96,
                  color: c.surfaceContainerHighest.withValues(alpha: 0.5),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: ImagenServicio(url: p.imagenUrl, tamano: 64),
                ),
                Positioned(
                  left: AppSpacing.sm,
                  top: AppSpacing.sm,
                  child: _Insignia(
                    texto: popular.destacado ? 'Destacado' : '#$posicion',
                    fondo: popular.destacado ? c.tertiaryContainer : c.primary,
                    color: popular.destacado ? c.onTertiaryContainer : c.onPrimary,
                  ),
                ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm + 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.servicio,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.labelSmall?.copyWith(color: c.primary, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Expanded(
                      child: Text(
                        p.nombre,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(precioProducto(p), style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    if (!popular.destacado) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.local_fire_department_outlined, size: 14, color: c.tertiary),
                          const SizedBox(width: 2),
                          Flexible(
                            child: Text(
                              '${popular.solicitudes} ${popular.solicitudes == 1 ? 'compra' : 'compras'}',
                              overflow: TextOverflow.ellipsis,
                              style: tema.textTheme.labelSmall?.copyWith(color: c.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Insignia extends StatelessWidget {
  const _Insignia({required this.texto, required this.fondo, required this.color});

  final String texto;
  final Color fondo;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
    decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(AppRadius.sm)),
    child: Text(
      texto,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700),
    ),
  );
}

// ====================================================================== Actividad reciente

class FilaOperacion extends StatelessWidget {
  const FilaOperacion({required this.operacion, required this.mostrarCliente, required this.onTap, super.key});

  final Operacion operacion;
  final bool mostrarCliente;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final o = operacion;
    final detalle = [
      if (mostrarCliente) o.nombreCliente else o.servicio,
      fechaCorta(o.fecha),
    ].whereType<String>().join(' · ');
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 2),
      leading: Container(
        width: 44,
        height: 44,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: tema.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: ImagenServicio(url: o.imagenUrl, tamano: 32),
      ),
      title: Text(o.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(detalle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(_moneda.format(o.monto), style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          EstadoOperacionChip(estado: o.estado),
        ],
      ),
    );
  }
}

class EstadoOperacionChip extends StatelessWidget {
  const EstadoOperacionChip({required this.estado, super.key});

  final EstadoOperacion estado;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final (fondo, texto, icono) = switch (estado) {
      EstadoOperacion.aprobada => (c.primaryContainer, c.onPrimaryContainer, Icons.check_circle_outline),
      EstadoOperacion.rechazada => (c.errorContainer, c.onErrorContainer, Icons.highlight_off),
      _ => (c.tertiaryContainer, c.onTertiaryContainer, Icons.schedule),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 12, color: texto),
          const SizedBox(width: 3),
          Text(
            estado.etiqueta,
            style: TextStyle(color: texto, fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
