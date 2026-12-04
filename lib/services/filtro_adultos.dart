import '../models.dart';

class FiltroAdultos {
  FiltroAdultos({required this.ocultar, List<String>? palabras})
    : palabras = (palabras ?? palabrasPorDefecto)
          .map((e) => _normalizar(e).trim())
          .where((e) => e.length >= 2)
          .toList();

  static const palabrasPorDefecto = [
    'xxx',
    'adult',
    'adulto',
    'adultos',
    '+18',
    '18+',
    'porn',
    'porno',
    'erotic',
    'erotico',
    'erotica',
    'playboy',
    'hustler',
    'brazzers',
  ];

  final bool ocultar;
  final List<String> palabras;

  static String _normalizar(String valor) => valor
      .toLowerCase()
      .replaceAll(RegExp('[áàäâã]'), 'a')
      .replaceAll(RegExp('[éèëê]'), 'e')
      .replaceAll(RegExp('[íìïî]'), 'i')
      .replaceAll(RegExp('[óòöôõ]'), 'o')
      .replaceAll(RegExp('[úùüû]'), 'u')
      .replaceAll('ñ', 'n');

  bool nombreAdulto(String nombre) {
    if (!ocultar) return false;
    final normalizado = _normalizar(nombre);
    return palabras.any(normalizado.contains);
  }

  Set<String> categoriasOcultas(List<Categoria> categorias) => ocultar
      ? categorias
            .where((e) => e.id.trim().isNotEmpty && nombreAdulto(e.nombre))
            .map((e) => e.id.trim())
            .toSet()
      : <String>{};

  bool permiteItem(StreamItem item, Set<String> categoriasOcultas) {
    if (!ocultar) return true;
    final categoriaId = item.categoriaId.trim();
    return !item.isAdult &&
        (categoriaId.isEmpty || !categoriasOcultas.contains(categoriaId)) &&
        !nombreAdulto(item.nombre);
  }

  List<StreamItem> itemsVisibles(
    List<StreamItem> items,
    List<Categoria> categorias,
  ) {
    final ocultas = categoriasOcultas(categorias);
    return items.where((e) => permiteItem(e, ocultas)).toList();
  }

  List<Categoria> categoriasVisibles(
    List<Categoria> categorias,
    List<StreamItem>? todos,
  ) {
    if (!ocultar && todos == null) return categorias;
    final ocultas = categoriasOcultas(categorias);
    final conContenido = todos
        ?.where((e) => permiteItem(e, ocultas))
        .map((e) => e.categoriaId.trim())
        .toSet();
    return categorias
        .where((e) => !ocultas.contains(e.id.trim()))
        .where((e) => conContenido?.contains(e.id.trim()) ?? true)
        .toList();
  }
}
