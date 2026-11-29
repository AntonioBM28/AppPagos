import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../domain/entities/desafio_verificacion.dart';
import '../../domain/usecases/auth_usecases.dart';

class VerificacionState extends Equatable {
  const VerificacionState({
    required this.desafio,
    required this.segundosParaExpirar,
    this.verificando = false,
    this.error,
    this.debeReiniciar = false,
  });

  final DesafioVerificacion desafio;
  final int segundosParaExpirar;
  final bool verificando;
  final String? error;

  /// El desafio ya no sirve (sin intentos o expirado): hay que volver al login.
  final bool debeReiniciar;

  bool get expirado => segundosParaExpirar == 0;
  bool get ocupado => verificando;

  VerificacionState copyWith({
    int? segundosParaExpirar,
    bool? verificando,
    String? error,
    bool? debeReiniciar,
  }) =>
      VerificacionState(
        desafio: desafio,
        segundosParaExpirar: segundosParaExpirar ?? this.segundosParaExpirar,
        verificando: verificando ?? this.verificando,
        error: error,
        debeReiniciar: debeReiniciar ?? this.debeReiniciar,
      );

  @override
  List<Object?> get props => [desafio, segundosParaExpirar, verificando, error, debeReiniciar];
}

/// Segundo paso del login con Google Authenticator (y su vinculacion la primera vez). El codigo
/// se valida en el servidor; al tener exito, el SessionManager abre la sesion y el router lleva al
/// inicio.
class VerificacionCubit extends Cubit<VerificacionState> {
  VerificacionCubit({
    required DesafioVerificacion desafio,
    required this._verificarCodigo,
    Duration tick = const Duration(seconds: 1),
  }) : super(VerificacionState(desafio: desafio, segundosParaExpirar: desafio.expiraEn.inSeconds)) {
    _reloj = Timer.periodic(tick, (_) => _avanzar());
  }

  final VerificarCodigo _verificarCodigo;
  late final Timer _reloj;

  Future<void> verificar(String codigo) async {
    if (state.ocupado || state.debeReiniciar) return;
    emit(state.copyWith(verificando: true));

    final resultado = await _verificarCodigo(desafioId: state.desafio.id, codigo: codigo);
    if (isClosed) return;
    resultado.fold(
      (_) => emit(state.copyWith(verificando: false)),
      (falla) => emit(
        state.copyWith(
          verificando: false,
          error: falla.message,
          // Sin intentos (429) o desafio que ya no sirve (410): solo queda iniciar sesion de nuevo
          debeReiniciar: falla is TooManyRequestsFailure || falla is GoneFailure,
        ),
      ),
    );
  }

  void _avanzar() {
    if (state.segundosParaExpirar == 0) return;
    emit(state.copyWith(segundosParaExpirar: state.segundosParaExpirar - 1, error: state.error));
  }

  @override
  Future<void> close() {
    _reloj.cancel();
    return super.close();
  }
}

/// Cierre de sesion desde el perfil.
class CerrarSesionCubit extends Cubit<bool> {
  CerrarSesionCubit(this._cerrarSesion) : super(false);

  final CerrarSesion _cerrarSesion;

  /// El estado es "cerrando". Al terminar, el router lleva al login.
  Future<void> cerrar() async {
    if (state) return;
    emit(true);
    await _cerrarSesion();
    if (!isClosed) emit(false);
  }
}
