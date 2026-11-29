import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/result/result.dart';
import '../../catalogo/domain/catalogo_repository.dart';
import '../../catalogo/domain/entities/producto.dart';
import '../../clientes/domain/entities/cliente.dart';
import '../../clientes/domain/usecases/clientes_usecases.dart';
import '../../historial/domain/operacion.dart';

/// Cada seccion del inicio carga por separado: si una falla, las demas se muestran igual
/// y solo esa ofrece reintentar.
class SeccionInicio<T> extends Equatable {
  const SeccionInicio({this.datos, this.cargando = false, this.error});

  final T? datos;
  final bool cargando;
  final String? error;

  /// Todavia no hay datos que mostrar (se pinta el esqueleto de carga).
  bool get esperando => datos == null && error == null;

  SeccionInicio<T> conCarga() => SeccionInicio(datos: datos, cargando: true);

  @override
  List<Object?> get props => [datos, cargando, error];
}

class InicioState extends Equatable {
  const InicioState({
    this.cliente = const SeccionInicio(),
    this.populares = const SeccionInicio(),
    this.recientes = const SeccionInicio(),
    this.saldoVisible = true,
  });

  /// Datos y cuentas del cliente (no aplica al EJECUTIVO).
  final SeccionInicio<ClienteDetalle> cliente;
  final SeccionInicio<List<ProductoPopular>> populares;

  /// Ultimas operaciones (del cliente, o de todos los clientes para el EJECUTIVO).
  final SeccionInicio<List<Operacion>> recientes;

  /// El cliente puede ocultar su saldo, por ejemplo en un lugar publico.
  final bool saldoVisible;

  bool get cargando => cliente.cargando || populares.cargando || recientes.cargando;

  /// Saldo total de las cuentas activas.
  double get saldoTotal =>
      (cliente.datos?.cuentas ?? const []).where((c) => c.activa).fold(0, (total, c) => total + c.saldo);

  InicioState copyWith({
    SeccionInicio<ClienteDetalle>? cliente,
    SeccionInicio<List<ProductoPopular>>? populares,
    SeccionInicio<List<Operacion>>? recientes,
    bool? saldoVisible,
  }) => InicioState(
    cliente: cliente ?? this.cliente,
    populares: populares ?? this.populares,
    recientes: recientes ?? this.recientes,
    saldoVisible: saldoVisible ?? this.saldoVisible,
  );

  @override
  List<Object?> get props => [cliente, populares, recientes, saldoVisible];
}

/// Resumen del inicio: saldo, productos mas solicitados y ultimas operaciones. Las tres
/// consultas van en paralelo y se ignora una recarga mientras otra sigue en curso.
class InicioCubit extends Cubit<InicioState> {
  InicioCubit({
    required this.clienteId,
    required this.obtenerCliente,
    required this.consultarPopulares,
    required this.consultarHistorial,
  }) : super(const InicioState());

  /// Nulo para el EJECUTIVO: no tiene cuentas propias.
  final int? clienteId;
  final ObtenerCliente obtenerCliente;
  final ConsultarPopulares consultarPopulares;
  final ConsultarHistorial consultarHistorial;

  static const cantidadRecientes = 3;

  bool get esCliente => clienteId != null;

  Future<void> cargar() async {
    if (state.cargando) return;
    emit(
      state.copyWith(
        cliente: esCliente ? state.cliente.conCarga() : null,
        populares: state.populares.conCarga(),
        recientes: state.recientes.conCarga(),
      ),
    );
    await Future.wait([if (esCliente) cargarCliente(), cargarPopulares(), cargarRecientes()]);
  }

  Future<void> cargarCliente() async {
    final id = clienteId;
    if (id == null) return;
    _emitir((s) => s.copyWith(cliente: s.cliente.conCarga()));
    final resultado = await obtenerCliente(id);
    _emitir((s) => s.copyWith(cliente: _seccion(resultado, s.cliente)));
  }

  Future<void> cargarPopulares() async {
    _emitir((s) => s.copyWith(populares: s.populares.conCarga()));
    final resultado = await consultarPopulares();
    _emitir((s) => s.copyWith(populares: _seccion(resultado, s.populares)));
  }

  Future<void> cargarRecientes() async {
    _emitir((s) => s.copyWith(recientes: s.recientes.conCarga()));
    final resultado = await consultarHistorial(const FiltroOperaciones(tamanio: cantidadRecientes));
    final operaciones = resultado.fold<Result<List<Operacion>>>(
      (pagina) => Success(pagina.operaciones),
      ErrorResult.new,
    );
    _emitir((s) => s.copyWith(recientes: _seccion(operaciones, s.recientes)));
  }

  void alternarSaldo() => emit(state.copyWith(saldoVisible: !state.saldoVisible));

  /// Si falla una recarga se conservan los datos anteriores junto con el error.
  static SeccionInicio<T> _seccion<T>(Result<T> resultado, SeccionInicio<T> anterior) => resultado.fold(
    (datos) => SeccionInicio(datos: datos),
    (falla) => SeccionInicio(datos: anterior.datos, error: falla.message),
  );

  void _emitir(InicioState Function(InicioState) cambio) {
    if (!isClosed) emit(cambio(state));
  }
}
