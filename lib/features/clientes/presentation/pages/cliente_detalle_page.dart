import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/utils/formateadores.dart';
import '../../domain/entities/cliente.dart';
import '../../domain/validaciones_cliente.dart';
import '../cubit/clientes_cubits.dart';

/// Detalle de un cliente. El EJECUTIVO puede editarlo y darlo de baja o reactivarlo;
/// el propio cliente solo puede editar sus datos.
class ClienteDetallePage extends StatefulWidget {
  const ClienteDetallePage({required this.titulo, required this.onEditar, this.puedeCambiarEstatus = false, super.key});

  final String titulo;

  /// Devuelve los datos actualizados cuando se guardaron cambios, o null si se cancelo.
  final Future<ClienteDetalle?> Function(int id) onEditar;
  final bool puedeCambiarEstatus;

  @override
  State<ClienteDetallePage> createState() => _ClienteDetallePageState();
}

class _ClienteDetallePageState extends State<ClienteDetallePage> {
  static final _moneda = NumberFormat.currency(locale: 'es_MX', symbol: r'$');
  static final _fecha = DateFormat("d 'de' MMMM 'de' y", 'es_MX');

  @override
  void initState() {
    super.initState();
    unawaited(context.read<ClienteDetalleCubit>().cargar());
  }

  Future<void> _editar(Cliente cliente) async {
    final cubit = context.read<ClienteDetalleCubit>();
    final actualizado = await widget.onEditar(cliente.id);
    if (actualizado != null) cubit.actualizado(actualizado);
  }

  Future<void> _cambiarEstatus(Cliente cliente) async {
    final cubit = context.read<ClienteDetalleCubit>();
    final darDeBaja = cliente.activo;
    final confirmado = await ConfirmDialog.mostrar(
      context,
      titulo: darDeBaja ? 'Dar de baja al cliente' : 'Reactivar al cliente',
      mensaje: darDeBaja
          ? '${cliente.nombreCompleto} ya no podrá iniciar sesión y sus cuentas quedarán inactivas. '
                'Sus datos y su historial se conservan, y puedes reactivarlo después.'
          : '${cliente.nombreCompleto} podrá volver a iniciar sesión. Sus cuentas se reactivan por separado.',
      textoConfirmar: darDeBaja ? 'Dar de baja' : 'Reactivar',
      esDestructiva: darDeBaja,
    );
    if (confirmado) await cubit.cambiarEstatus(activo: !darDeBaja);
  }

  Future<void> _abonar(List<CuentaResumen> cuentas) async {
    final cubit = context.read<ClienteDetalleCubit>();
    final abono = await showDialog<_Abono>(
      context: context,
      builder: (_) => _DialogoAbono(cuentas: cuentas),
    );
    if (abono != null) {
      await cubit.abonar(abono.numeroCuenta, monto: abono.monto, concepto: abono.concepto);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ClienteDetalleCubit, ClienteDetalleState>(
      listener: (context, estado) {
        if (estado.aviso != null) AppSnackbar.mostrar(context, estado.aviso!, tipo: TipoAviso.exito);
        if (estado.error != null && estado.detalle != null) {
          AppSnackbar.mostrar(context, estado.error!, tipo: TipoAviso.error);
        }
      },
      builder: (context, estado) {
        final detalle = estado.detalle;
        return Scaffold(
          appBar: AppBar(
            title: Text(widget.titulo),
            actions: [
              if (detalle != null)
                IconButton(
                  tooltip: 'Editar datos',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _editar(detalle.cliente),
                ),
            ],
          ),
          body: switch (estado) {
            ClienteDetalleState(cargando: true, detalle: null) => const LoadingView(mensaje: 'Cargando datos'),
            ClienteDetalleState(detalle: null, :final error) => ErrorView(
              mensaje: error ?? 'No fue posible cargar los datos',
              onReintentar: context.read<ClienteDetalleCubit>().cargar,
            ),
            _ => _contenido(detalle!, estado),
          },
        );
      },
    );
  }

  Widget _contenido(ClienteDetalle detalle, ClienteDetalleState estado) {
    final c = detalle.cliente;
    final cambiandoEstatus = estado.cambiandoEstatus;
    final cuentasActivas = [
      for (final cuenta in detalle.cuentas)
        if (cuenta.activa) cuenta,
    ];
    return ContenidoCentrado(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _EncabezadoCliente(cliente: c),
          const SizedBox(height: AppSpacing.md),
          _Grupo(
            titulo: 'Datos personales',
            icono: Icons.badge_outlined,
            datos: {
              'Fecha de nacimiento': _fecha.format(c.fechaNacimiento),
              'Sexo': c.sexo.etiqueta,
              'CURP': c.curp,
              'RFC': c.rfc,
              'Nacionalidad': c.nacionalidad,
              'Estado civil': c.estadoCivil.etiqueta,
            },
          ),
          _Grupo(
            titulo: 'Contacto',
            icono: Icons.contact_phone_outlined,
            datos: {
              'Correo': c.correo,
              'Teléfono móvil': c.telefonoMovil,
              if (c.telefonoAlternativo != null) 'Teléfono alternativo': c.telefonoAlternativo!,
            },
          ),
          _Grupo(titulo: 'Domicilio', icono: Icons.home_outlined, datos: {'Dirección': c.domicilio.resumen}),
          _Grupo(
            titulo: 'Información laboral',
            icono: Icons.work_outline,
            datos: {
              'Ocupación': c.ocupacion?.etiqueta ?? 'Sin especificar',
              'Empresa': c.empresa ?? 'Sin especificar',
              'Ingreso mensual': c.rangoIngresoMensual?.etiqueta ?? 'Sin especificar',
            },
          ),
          _Grupo(
            titulo: 'Cuentas',
            icono: Icons.account_balance_wallet_outlined,
            datos: {
              for (final cuenta in detalle.cuentas)
                cuenta.numeroCuenta: '${_moneda.format(cuenta.saldo)} · ${cuenta.activa ? 'Activa' : 'Inactiva'}',
              if (detalle.cuentas.isEmpty) 'Sin cuentas': '',
            },
          ),
          // El saldo con el que el cliente compra solo lo asigna el ejecutivo
          if (widget.puedeCambiarEstatus && c.activo && cuentasActivas.isNotEmpty)
            AppButton(
              texto: 'Abonar saldo',
              icono: Icons.add_card_outlined,
              expandir: true,
              cargando: estado.abonando,
              onPressed: () => unawaited(_abonar(cuentasActivas)),
            ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            texto: 'Editar datos',
            icono: Icons.edit_outlined,
            variante: AppButtonVariante.secundario,
            expandir: true,
            onPressed: () => _editar(c),
          ),
          if (widget.puedeCambiarEstatus) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              texto: c.activo ? 'Dar de baja' : 'Reactivar cliente',
              icono: c.activo ? Icons.person_off_outlined : Icons.person_add_alt_1_outlined,
              variante: AppButtonVariante.texto,
              expandir: true,
              cargando: cambiandoEstatus,
              onPressed: () => unawaited(_cambiarEstatus(c)),
            ),
          ],
        ],
      ),
    );
  }
}

/// Encabezado del cliente: iniciales, nombre completo, correo y estatus.
class _EncabezadoCliente extends StatelessWidget {
  const _EncabezadoCliente({required this.cliente});

  final Cliente cliente;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    final iniciales = [
      cliente.nombre,
      cliente.apellidoPaterno,
    ].where((p) => p.isNotEmpty).map((p) => p[0].toUpperCase()).join();
    final verde = AppColors.exitoPara(tema.brightness);
    final (fondo, color, icono, estatus) = cliente.activo
        ? (verde.withValues(alpha: 0.15), verde, Icons.check_circle, 'Activo')
        : (c.errorContainer, c.onErrorContainer, Icons.block, 'De baja');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [c.primary, Color.lerp(c.primary, c.tertiary, 0.55)!],
                  ),
                ),
                child: Text(iniciales, style: tema.textTheme.titleLarge?.copyWith(color: c.onPrimary)),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(cliente.nombreCompleto, style: tema.textTheme.titleLarge)),
                  const SizedBox(height: 2),
                  Text(
                    cliente.correo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodyMedium?.copyWith(color: c.onSurfaceVariant),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                    decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(AppRadius.sm)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icono, size: 14, color: color),
                        const SizedBox(width: AppSpacing.xs),
                        Text(estatus, style: tema.textTheme.labelMedium?.copyWith(color: color)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grupo de datos con titulo e icono. En pantallas anchas los datos van en dos columnas.
class _Grupo extends StatelessWidget {
  const _Grupo({required this.titulo, required this.icono, required this.datos});

  final String titulo;
  final IconData icono;
  final Map<String, String> datos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icono, size: 20, color: c.primary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Semantics(header: true, child: Text(titulo, style: tema.textTheme.titleMedium))),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              LayoutBuilder(
                builder: (context, restricciones) {
                  final dosColumnas = restricciones.maxWidth >= 520;
                  final ancho = dosColumnas ? (restricciones.maxWidth - AppSpacing.md) / 2 : restricciones.maxWidth;
                  return Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.md,
                    children: [
                      for (final dato in datos.entries)
                        SizedBox(
                          width: ancho,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(dato.key, style: tema.textTheme.labelMedium?.copyWith(color: c.onSurfaceVariant)),
                              if (dato.value.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                SelectableText(
                                  dato.value,
                                  style: tema.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef _Abono = ({String numeroCuenta, double monto, String? concepto});

/// Captura del abono: cuenta (si tiene varias activas), monto y concepto opcional.
class _DialogoAbono extends StatefulWidget {
  const _DialogoAbono({required this.cuentas});

  final List<CuentaResumen> cuentas;

  @override
  State<_DialogoAbono> createState() => _DialogoAbonoState();
}

class _DialogoAbonoState extends State<_DialogoAbono> {
  static final _moneda = NumberFormat.currency(locale: 'es_MX', symbol: r'$');

  final _formulario = GlobalKey<FormState>();
  final _monto = TextEditingController();
  final _concepto = TextEditingController();
  late CuentaResumen _cuenta = widget.cuentas.first;

  @override
  void dispose() {
    _monto.dispose();
    _concepto.dispose();
    super.dispose();
  }

  void _confirmar() {
    if (!(_formulario.currentState?.validate() ?? false)) return;
    final concepto = ValidacionesCliente.limpiar(_concepto.text);
    Navigator.of(context).pop<_Abono>((
      numeroCuenta: _cuenta.numeroCuenta,
      monto: double.parse(ValidacionesCliente.limpiar(_monto.text).replaceAll(',', '')),
      concepto: concepto.isEmpty ? null : concepto,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Abonar saldo'),
      content: SingleChildScrollView(
        child: Form(
          key: _formulario,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.cuentas.length > 1)
                DropdownButtonFormField<CuentaResumen>(
                  initialValue: _cuenta,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Cuenta'),
                  items: [
                    for (final c in widget.cuentas)
                      DropdownMenuItem(value: c, child: Text('${c.numeroCuenta} · ${_moneda.format(c.saldo)}')),
                  ],
                  onChanged: (c) => setState(() => _cuenta = c ?? _cuenta),
                )
              else
                Text('Cuenta ${_cuenta.numeroCuenta}\nSaldo actual: ${_moneda.format(_cuenta.saldo)}'),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _monto,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: Formateadores.importe,
                decoration: const InputDecoration(
                  labelText: 'Monto',
                  prefixText: r'$ ',
                  helperText: r'De $1.00 a $50,000.00 por abono',
                ),
                validator: ValidacionesCliente.montoAbono,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _concepto,
                inputFormatters: Formateadores.textoSeguro(100),
                decoration: const InputDecoration(
                  labelText: 'Concepto (opcional)',
                  hintText: 'Ej. Depósito en sucursal',
                ),
                validator: (v) => ValidacionesCliente.texto(v, campo: 'El concepto', maximo: 100, obligatorio: false),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(onPressed: _confirmar, child: const Text('Abonar')),
      ],
    );
  }
}
