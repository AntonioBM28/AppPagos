import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/breakpoints.dart';
import '../../../catalogo/domain/entities/producto.dart';
import '../../../historial/domain/operacion.dart';
import '../inicio_cubit.dart';
import '../widgets/inicio_widgets.dart';

/// Inicio. El CLIENTE ve su saldo, accesos rapidos, los productos mas solicitados y sus
/// ultimas compras; el EJECUTIVO ve accesos a la administracion, los mas solicitados y las
/// ultimas operaciones de los clientes. Cada seccion carga y falla por separado, y se
/// actualiza deslizando hacia abajo.
class InicioPage extends StatefulWidget {
  const InicioPage({
    required this.esEjecutivo,
    required this.usuario,
    required this.onVerCatalogo,
    required this.onVerHistorial,
    this.onComprar,
    this.onMisDatos,
    this.onNip,
    this.onClientes,
    this.onNuevoCliente,
    super.key,
  });

  final bool esEjecutivo;

  /// Correo de la sesion; se usa en el saludo del EJECUTIVO.
  final String? usuario;
  final VoidCallback onVerCatalogo;
  final VoidCallback onVerHistorial;

  /// Solo CLIENTE.
  final ValueChanged<Producto>? onComprar;
  final VoidCallback? onMisDatos;
  final VoidCallback? onNip;

  /// Solo EJECUTIVO.
  final VoidCallback? onClientes;
  final VoidCallback? onNuevoCliente;

  @override
  State<InicioPage> createState() => _InicioPageState();
}

class _InicioPageState extends State<InicioPage> {
  static final _fechaLarga = DateFormat("EEEE d 'de' MMMM", 'es_MX');
  static const _anchoMaximo = 1180.0;

  InicioCubit get _cubit => context.read<InicioCubit>();

  @override
  void initState() {
    super.initState();
    // Una sola carga al abrir: al volver a la pestana se conserva lo ya consultado
    if (_cubit.state.populares.esperando) unawaited(_cubit.cargar());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<InicioCubit, InicioState>(
          builder: (context, estado) => RefreshIndicator(
            onRefresh: _cubit.cargar,
            child: LayoutBuilder(
              builder: (context, restricciones) {
                final amplio = TamanoVentana.deAncho(restricciones.maxWidth) == TamanoVentana.expandido;
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(
                    horizontal: amplio ? AppSpacing.xl : AppSpacing.md,
                    vertical: AppSpacing.md,
                  ),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: _anchoMaximo),
                        child: amplio ? _dosColumnas(estado) : _unaColumna(estado),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ Layouts

  Widget _unaColumna(InicioState estado) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _encabezado(estado),
      const SizedBox(height: AppSpacing.lg),
      if (!widget.esEjecutivo) ...[_saldo(estado), const SizedBox(height: AppSpacing.lg)],
      AccesosRapidos(accesos: _accesos),
      const SizedBox(height: AppSpacing.xl),
      _populares(estado, cuadricula: false),
      const SizedBox(height: AppSpacing.xl),
      _recientes(estado),
      const SizedBox(height: AppSpacing.lg),
    ],
  );

  Widget _dosColumnas(InicioState estado) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _encabezado(estado),
      const SizedBox(height: AppSpacing.lg),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.esEjecutivo) ...[_saldo(estado), const SizedBox(height: AppSpacing.lg)],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: AccesosRapidos(accesos: _accesos),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                _recientes(estado),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xl),
          Expanded(flex: 7, child: _populares(estado, cuadricula: true)),
        ],
      ),
    ],
  );

  // ------------------------------------------------------------------ Encabezado

  Widget _encabezado(InicioState estado) {
    final tema = Theme.of(context);
    final nombre = estado.cliente.datos?.cliente.nombre;
    final ahora = DateTime.now();
    final saludo = ahora.hour < 12 ? 'Buenos días' : (ahora.hour < 19 ? 'Buenas tardes' : 'Buenas noches');
    final fecha = _fechaLarga.format(ahora);
    final titulo = widget.esEjecutivo ? 'Panel del ejecutivo' : (nombre == null ? saludo : '$saludo, $nombre');
    final iniciales = widget.esEjecutivo
        ? 'EJ'
        : (nombre == null || nombre.isEmpty ? '?' : nombre.substring(0, 1).toUpperCase());

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${fecha[0].toUpperCase()}${fecha.substring(1)}',
                style: tema.textTheme.labelLarge?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 2),
              Semantics(
                header: true,
                child: Text(
                  titulo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (widget.esEjecutivo && widget.usuario != null)
                Text(
                  widget.usuario!,
                  style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        if (estado.cargando)
          const Padding(
            padding: EdgeInsets.only(right: AppSpacing.sm),
            child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        ExcludeSemantics(
          child: CircleAvatar(
            radius: 24,
            backgroundColor: tema.colorScheme.primaryContainer,
            foregroundColor: tema.colorScheme.onPrimaryContainer,
            child: Text(iniciales, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ Saldo

  Widget _saldo(InicioState estado) {
    final seccion = estado.cliente;
    if (seccion.esperando) return const Esqueleto(alto: 210, radio: AppRadius.lg);
    if (seccion.datos == null) {
      return ErrorSeccion(mensaje: seccion.error!, onReintentar: () => unawaited(_cubit.cargarCliente()));
    }
    return TarjetaSaldo(
      cuentas: seccion.datos!.cuentas,
      saldoTotal: estado.saldoTotal,
      visible: estado.saldoVisible,
      onAlternarVisible: _cubit.alternarSaldo,
      onComprar: widget.onVerCatalogo,
      onVerCompras: widget.onVerHistorial,
    );
  }

  List<AccesoRapido> get _accesos => widget.esEjecutivo
      ? [
          if (widget.onClientes != null)
            AccesoRapido(etiqueta: 'Clientes', icono: Icons.groups_outlined, onTap: widget.onClientes!),
          if (widget.onNuevoCliente != null)
            AccesoRapido(
              etiqueta: 'Nuevo cliente',
              icono: Icons.person_add_alt_outlined,
              onTap: widget.onNuevoCliente!,
            ),
          AccesoRapido(etiqueta: 'Catálogo', icono: Icons.storefront_outlined, onTap: widget.onVerCatalogo),
          AccesoRapido(etiqueta: 'Operaciones', icono: Icons.manage_search_outlined, onTap: widget.onVerHistorial),
        ]
      : [
          AccesoRapido(etiqueta: 'Catálogo', icono: Icons.storefront_outlined, onTap: widget.onVerCatalogo),
          AccesoRapido(etiqueta: 'Mis compras', icono: Icons.receipt_long_outlined, onTap: widget.onVerHistorial),
          if (widget.onMisDatos != null)
            AccesoRapido(etiqueta: 'Mis datos', icono: Icons.badge_outlined, onTap: widget.onMisDatos!),
          if (widget.onNip != null) AccesoRapido(etiqueta: 'Mi NIP', icono: Icons.pin_outlined, onTap: widget.onNip!),
        ];

  // ------------------------------------------------------------------ Mas solicitados

  Widget _populares(InicioState estado, {required bool cuadricula}) {
    final seccion = estado.populares;
    final productos = seccion.datos ?? const <ProductoPopular>[];
    final Widget contenido;
    if (seccion.esperando) {
      contenido = _listaPopulares(cuadricula, 4, (_) => const Esqueleto(alto: 236, radio: AppRadius.lg));
    } else if (seccion.datos == null) {
      contenido = ErrorSeccion(mensaje: seccion.error!, onReintentar: () => unawaited(_cubit.cargarPopulares()));
    } else if (productos.isEmpty) {
      contenido = Text('Aún no hay productos en el catálogo.', style: Theme.of(context).textTheme.bodyMedium);
    } else {
      var ranking = 0;
      final posiciones = [for (final p in productos) p.destacado ? 0 : ++ranking];
      contenido = _listaPopulares(
        cuadricula,
        productos.length,
        (i) => TarjetaPopular(
          popular: productos[i],
          posicion: posiciones[i],
          onTap: widget.onComprar == null ? widget.onVerCatalogo : () => widget.onComprar!(productos[i].producto),
        ),
      );
    }
    final hayCompras = productos.any((p) => !p.destacado);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TituloSeccion(
          titulo: 'Los más solicitados',
          subtitulo: hayCompras || seccion.esperando
              ? 'Lo que más compran los clientes en los últimos 90 días'
              : 'Productos destacados del catálogo',
          accion: 'Ver catálogo',
          onAccion: widget.onVerCatalogo,
        ),
        const SizedBox(height: AppSpacing.md),
        contenido,
      ],
    );
  }

  Widget _listaPopulares(bool cuadricula, int cantidad, Widget Function(int) tarjeta) {
    if (cuadricula) {
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: cantidad,
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 210,
          mainAxisExtent: 236,
          crossAxisSpacing: AppSpacing.md,
          mainAxisSpacing: AppSpacing.md,
        ),
        itemBuilder: (_, i) => tarjeta(i),
      );
    }
    // En pantallas angostas se desliza de lado; la tarjeta cortada al borde indica que hay mas
    return SizedBox(
      height: 236,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: cantidad,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (_, i) => SizedBox(width: 168, child: tarjeta(i)),
      ),
    );
  }

  // ------------------------------------------------------------------ Actividad reciente

  Widget _recientes(InicioState estado) {
    final seccion = estado.recientes;
    final operaciones = seccion.datos ?? const <Operacion>[];
    final Widget contenido;
    if (seccion.esperando) {
      contenido = Column(
        children: [
          for (var i = 0; i < InicioCubit.cantidadRecientes; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
              child: Esqueleto(alto: 64),
            ),
        ],
      );
    } else if (seccion.datos == null) {
      contenido = ErrorSeccion(mensaje: seccion.error!, onReintentar: () => unawaited(_cubit.cargarRecientes()));
    } else if (operaciones.isEmpty) {
      contenido = _SinOperaciones(esEjecutivo: widget.esEjecutivo, onVerCatalogo: widget.onVerCatalogo);
    } else {
      contenido = Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < operaciones.length; i++) ...[
              if (i > 0) const Divider(height: 1, indent: AppSpacing.md, endIndent: AppSpacing.md),
              FilaOperacion(
                operacion: operaciones[i],
                mostrarCliente: widget.esEjecutivo,
                onTap: widget.onVerHistorial,
              ),
            ],
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TituloSeccion(
          titulo: widget.esEjecutivo ? 'Últimas operaciones' : 'Actividad reciente',
          accion: operaciones.isEmpty ? null : 'Ver todo',
          onAccion: widget.onVerHistorial,
        ),
        const SizedBox(height: AppSpacing.sm),
        contenido,
      ],
    );
  }
}

class _SinOperaciones extends StatelessWidget {
  const _SinOperaciones({required this.esEjecutivo, required this.onVerCatalogo});

  final bool esEjecutivo;
  final VoidCallback onVerCatalogo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            Icon(Icons.receipt_long_outlined, size: 40, color: tema.colorScheme.outline),
            const SizedBox(height: AppSpacing.sm),
            Text(
              esEjecutivo ? 'Todavía no hay operaciones' : 'Aún no tienes compras',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              esEjecutivo
                  ? 'Aquí verás las compras más recientes de los clientes.'
                  : 'Recarga tiempo aire o paga tus servicios desde el catálogo.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            if (!esEjecutivo) ...[
              const SizedBox(height: AppSpacing.md),
              FilledButton.tonalIcon(
                onPressed: onVerCatalogo,
                icon: const Icon(Icons.storefront_outlined),
                label: const Text('Explorar catálogo'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
