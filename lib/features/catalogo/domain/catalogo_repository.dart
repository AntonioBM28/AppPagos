import '../../../core/result/result.dart';
import 'entities/producto.dart';

/// Catalogo de productos de GestoPago: solo consulta, no se puede modificar.
abstract interface class CatalogoRepository {
  Future<Result<PaginaProductos>> consultar(FiltroProductos filtro);

  /// Hasta 8 productos con mas solicitudes de compra (los calcula el servidor).
  Future<Result<List<ProductoPopular>>> populares();
}

class ConsultarCatalogo {
  const ConsultarCatalogo(this._repositorio);
  final CatalogoRepository _repositorio;

  Future<Result<PaginaProductos>> call(FiltroProductos filtro) => _repositorio.consultar(filtro);
}

class ConsultarPopulares {
  const ConsultarPopulares(this._repositorio);
  final CatalogoRepository _repositorio;

  Future<Result<List<ProductoPopular>>> call() => _repositorio.populares();
}
