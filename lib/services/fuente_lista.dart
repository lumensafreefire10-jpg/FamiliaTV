import '../models.dart';

/// Origen del catálogo de una lista: Xtream Codes o un archivo M3U.
///
/// Catálogos, reproductor e historial trabajan solo con esta interfaz.
abstract class FuenteLista {
  /// Identifica la lista para el historial. En M3U solo la URL está llena.
  XtreamCredenciales get credenciales;

  /// Formato inicial de los canales en vivo (`m3u8` o `ts`).
  String get formatoEnVivo;

  /// Si el reproductor puede alternar entre `.m3u8` y `.ts` cuando falla.
  bool get reintentaFormatos;

  void cerrar();

  /// Comprueba que la lista responde. Lanza una excepción si está caída.
  Future<void> verificar();

  Future<List<Categoria>> categorias(bool peliculas);
  Future<List<StreamItem>> items(bool peliculas, String? categoria);
  Future<List<Categoria>> categoriasSeries();
  Future<List<StreamItem>> series(String? categoria);
  Future<List<Episodio>> episodios(String serieId);

  String urlCanal(StreamItem item, String formato);
  String urlPelicula(StreamItem item, {String? formato});
  String urlEpisodio(Episodio episodio);
}
