import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import 'player_screen.dart';
import 'serie_screen.dart';

enum OrdenCatalogo { proveedor, alfabeto, calificacion, recientes }

extension EtiquetaOrden on OrdenCatalogo {
  String get etiqueta => switch (this) {
    OrdenCatalogo.proveedor => 'Orden del proveedor',
    OrdenCatalogo.alfabeto => 'A–Z',
    OrdenCatalogo.calificacion => 'Calificación',
    OrdenCatalogo.recientes => 'Fecha de adición',
  };
  IconData get icono => switch (this) {
    OrdenCatalogo.proveedor => Icons.layers_outlined,
    OrdenCatalogo.alfabeto => Icons.sort_by_alpha,
    OrdenCatalogo.calificacion => Icons.star_outline,
    OrdenCatalogo.recientes => Icons.schedule,
  };
}

class BibliotecaScreen extends StatefulWidget {
  const BibliotecaScreen({super.key, this.soloCanales = false});
  final bool soloCanales;
  @override
  State<BibliotecaScreen> createState() => _BibliotecaScreenState();
}

class _BibliotecaScreenState extends State<BibliotecaScreen> {
  final busqueda = TextEditingController();
  final categoriasScroll = ScrollController();
  bool mostrarSeries = false;
  bool cuadricula = true;
  bool mostrarCategorias = false;
  double posterSize = 128;
  bool sizeInitialized = false;
  OrdenCatalogo ordenPeliculas = OrdenCatalogo.proveedor;
  OrdenCatalogo ordenSeries = OrdenCatalogo.proveedor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!sizeInitialized) {
      posterSize = MediaQuery.sizeOf(context).width >= 900 ? 180 : 128;
      sizeInitialized = true;
    }
  }

  @override
  void dispose() {
    busqueda.dispose();
    categoriasScroll.dispose();
    super.dispose();
  }

  OrdenCatalogo get orden => mostrarSeries ? ordenSeries : ordenPeliculas;
  void _cambiarOrden(OrdenCatalogo nuevo) => setState(() {
    if (mostrarSeries) {
      ordenSeries = nuevo;
    } else {
      ordenPeliculas = nuevo;
    }
  });

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final contenido = widget.soloCanales
        ? app.canales
        : mostrarSeries
        ? app.series
        : app.peliculas;
    final query = busqueda.text.trim().toLowerCase();
    final categorias = app.categoriasVisibles(contenido);
    final items = app
        .itemsVisibles(contenido)
        .where((e) => e.nombre.toLowerCase().contains(query))
        .toList();
    if (!widget.soloCanales) _ordenarItems(items);
    return LayoutBuilder(
      builder: (context, constraints) {
        final ancho = constraints.maxWidth;
        return NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.soloCanales ? 'TV en vivo' : 'Biblioteca',
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Text(
                          '${items.length} títulos',
                          style: const TextStyle(color: Paleta.tenue),
                        ),
                      ],
                    ),
                  ),
                  if (app.listas.length > 1)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: _selectorLista(app, ancho),
                    ),
                  if (!widget.soloCanales)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Paleta.tarjeta,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            _segmento('Películas', false),
                            _segmento('Series', true),
                          ],
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: busqueda,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: widget.soloCanales
                                  ? 'Buscar canales'
                                  : 'Buscar títulos',
                              prefixIcon: const Icon(Icons.search),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                        if (!widget.soloCanales) ...[
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: _mostrarOpciones,
                            icon: const Icon(Icons.tune, size: 19),
                            label: ancho > 560
                                ? Text(orden.etiqueta)
                                : const Text('Ordenar'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Paleta.turquesa,
                              side: const BorderSide(color: Paleta.borde),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 14,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!widget.soloCanales)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Row(
                        children: [
                          const Text(
                            'Vista',
                            style: TextStyle(color: Paleta.tenue),
                          ),
                          const Spacer(),
                          IconButton.filledTonal(
                            tooltip: 'Cuadrícula',
                            onPressed: () => setState(() => cuadricula = true),
                            icon: Icon(
                              Icons.grid_view_rounded,
                              color: cuadricula
                                  ? Paleta.turquesa
                                  : Paleta.tenue,
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton.filledTonal(
                            tooltip: 'Lista',
                            onPressed: () => setState(() => cuadricula = false),
                            icon: Icon(
                              Icons.view_list_rounded,
                              color: cuadricula
                                  ? Paleta.tenue
                                  : Paleta.turquesa,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (categorias.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: () => setState(
                            () => mostrarCategorias = !mostrarCategorias,
                          ),
                          icon: Icon(
                            mostrarCategorias
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                          ),
                          label: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: (ancho - 120).clamp(80.0, 400.0),
                            ),
                            child: Text(
                              mostrarCategorias
                                  ? 'Ocultar categorías'
                                  : 'Categorías: ${_categoriaActual(contenido)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Paleta.turquesa,
                            side: const BorderSide(color: Paleta.borde),
                          ),
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 180),
                      alignment: Alignment.topCenter,
                      child: mostrarCategorias
                          ? _barraCategorias(app, contenido, categorias, ancho)
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                ],
              ),
            ),
          ],
          body: contenido.cargando || contenido.cargandoCategorias
              ? const Center(child: CircularProgressIndicator())
              : contenido.error != null
              ? AvisoError(reintentar: () => _reintentar(app, contenido))
              : items.isEmpty
              ? Center(
                  child: Text(
                    query.isEmpty
                        ? 'No hay contenido en esta categoría.'
                        : 'No se encontraron resultados.',
                    style: const TextStyle(color: Paleta.tenue),
                  ),
                )
              : widget.soloCanales
              ? _canales(app, items, ancho)
              : cuadricula
              ? _posteres(app, items, ancho)
              : _lista(app, items),
        );
      },
    );
  }

  Widget _barraCategorias(
    AppState app,
    Contenido contenido,
    List<Categoria> categorias,
    double ancho,
  ) {
    final escritorio = ancho >= 600;
    final lista = ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.stylus,
        },
      ),
      child: Scrollbar(
        controller: categoriasScroll,
        thumbVisibility: escritorio,
        interactive: true,
        child: ListView(
          controller: categoriasScroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            _chip(app, contenido, null, 'Todos'),
            for (final categoria in categorias)
              _chip(app, contenido, categoria.id, categoria.nombre),
          ],
        ),
      ),
    );
    if (!escritorio) return SizedBox(height: 52, child: lista);
    return SizedBox(
      height: 62,
      child: Row(
        children: [
          IconButton(
            tooltip: 'Ver categorías anteriores',
            onPressed: () => _moverCategorias(-1),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(child: lista),
          IconButton(
            tooltip: 'Ver más categorías',
            onPressed: () => _moverCategorias(1),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  void _moverCategorias(int sentido) {
    if (!categoriasScroll.hasClients) return;
    final posicion = categoriasScroll.position;
    final destino =
        (posicion.pixels + sentido * posicion.viewportDimension * .7)
            .clamp(posicion.minScrollExtent, posicion.maxScrollExtent)
            .toDouble();
    categoriasScroll.animateTo(
      destino,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
    );
  }

  Widget _segmento(String label, bool series) {
    final elegido = mostrarSeries == series;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() {
          mostrarSeries = series;
          busqueda.clear();
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: elegido ? Paleta.tarjeta2 : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: elegido ? FontWeight.w700 : FontWeight.w500,
              color: elegido ? Paleta.texto : Paleta.tenue,
            ),
          ),
        ),
      ),
    );
  }

  String _categoriaActual(Contenido contenido) {
    if (contenido.seleccion == null) return 'Todos';
    for (final categoria in contenido.categorias) {
      if (categoria.id == contenido.seleccion) return categoria.nombre;
    }
    return 'Todos';
  }

  Widget _selectorLista(AppState app, double ancho) {
    final actual = app.listaEnUso;
    final etiqueta = actual == null
        ? 'Elegir lista'
        : app.etiquetaLista(actual);
    final boton = Chip(
      avatar: const Icon(Icons.satellite_alt, size: 18, color: Paleta.turquesa),
      label: Text('$etiqueta ▾', overflow: TextOverflow.ellipsis),
      backgroundColor: Paleta.tarjeta,
    );
    if (ancho < 600) {
      return InkWell(onTap: () => _mostrarListas(app), child: boton);
    }
    return PopupMenuButton<int>(
      tooltip: 'Elegir lista',
      onSelected: app.elegirLista,
      itemBuilder: (_) => [
        for (var i = 0; i < app.listas.length; i++)
          PopupMenuItem<int>(
            value: app.listas[i].id,
            child: Text(
              '${app.etiquetaLista(app.listas[i])}${i == 0 ? ' (principal)' : ''}${app.listasSinRespuesta.contains(app.listas[i].id) ? ' (sin respuesta)' : ''}',
              style: TextStyle(
                color: app.listasSinRespuesta.contains(app.listas[i].id)
                    ? Paleta.tenue
                    : null,
              ),
            ),
          ),
      ],
      child: boton,
    );
  }

  void _mostrarListas(AppState app) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Paleta.tarjeta,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Elegir lista')),
            for (var i = 0; i < app.listas.length; i++)
              ListTile(
                title: Text(
                  '${app.etiquetaLista(app.listas[i])}${i == 0 ? ' (principal)' : ''}',
                  style: TextStyle(
                    color: app.listasSinRespuesta.contains(app.listas[i].id)
                        ? Paleta.tenue
                        : null,
                  ),
                ),
                subtitle: app.listasSinRespuesta.contains(app.listas[i].id)
                    ? const Text('Sin respuesta')
                    : null,
                selected: app.listaEnUsoId == app.listas[i].id,
                onTap: () {
                  final id = app.listas[i].id;
                  Navigator.of(context).pop();
                  app.elegirLista(id);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(AppState app, Contenido contenido, String? id, String label) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ChoiceChip(
          label: Text(label),
          selected: contenido.seleccion == id,
          selectedColor: Paleta.turquesa.withValues(alpha: .18),
          labelStyle: TextStyle(
            color: contenido.seleccion == id ? Paleta.turquesa : Paleta.texto,
          ),
          onSelected: (_) => widget.soloCanales
              ? app.seleccionarCategoria(false, id)
              : mostrarSeries
              ? app.seleccionarCategoriaSerie(id)
              : app.seleccionarCategoria(true, id),
        ),
      );

  void _ordenarItems(List<StreamItem> items) {
    switch (orden) {
      case OrdenCatalogo.proveedor:
        break;
      case OrdenCatalogo.alfabeto:
        items.sort(
          (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
        );
      case OrdenCatalogo.calificacion:
        items.sort(
          (a, b) => (double.tryParse(b.rating ?? '') ?? 0).compareTo(
            double.tryParse(a.rating ?? '') ?? 0,
          ),
        );
      case OrdenCatalogo.recientes:
        items.sort((a, b) => b.agregado.compareTo(a.agregado));
    }
  }

  void _reintentar(AppState app, Contenido contenido) {
    if (contenido.categorias.isEmpty) {
      if (widget.soloCanales) {
        app.cargarCategorias(false);
      } else if (mostrarSeries) {
        app.cargarCategoriasSeries();
      } else {
        app.cargarCategorias(true);
      }
    } else if (widget.soloCanales) {
      app.seleccionarCategoria(false, contenido.seleccion);
    } else if (mostrarSeries) {
      app.seleccionarCategoriaSerie(contenido.seleccion);
    } else {
      app.seleccionarCategoria(true, contenido.seleccion);
    }
  }

  Widget _canales(AppState app, List<StreamItem> items, double ancho) {
    final columnas = ancho >= 820 ? (ancho / 350).floor().clamp(2, 3) : 1;
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columnas,
        mainAxisExtent: 82,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemBuilder: (context, index) => Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _abrir(app, items[index]),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: ImagenRed(
                      url: items[index].imagen,
                      icono: Icons.live_tv,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  items[index].nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(12),
                child: Icon(Icons.play_circle, color: Paleta.turquesa),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _posteres(AppState app, List<StreamItem> items, double ancho) {
    const gap = 12.0;
    const padding = 16.0;
    final columnas = ((ancho - padding * 2 + gap) / (posterSize + gap))
        .floor()
        .clamp(1, 9);
    final anchoPoster = (ancho - padding * 2 - (columnas - 1) * gap) / columnas;
    return GridView.builder(
      padding: const EdgeInsets.all(padding),
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columnas,
        crossAxisSpacing: gap,
        mainAxisSpacing: 18,
        mainAxisExtent: anchoPoster * 1.5 + 44,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _abrir(app, item),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: anchoPoster * 1.5,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: ImagenRed(
                        url: item.imagen,
                        icono: mostrarSeries ? Icons.tv : Icons.movie,
                        fit: BoxFit.contain,
                      ),
                    ),
                    if (item.rating != null)
                      Positioned(
                        top: 6,
                        left: 6,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .82),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.star,
                                  color: Paleta.ambar,
                                  size: 14,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  item.rating!,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 7),
              SizedBox(
                height: 37,
                child: Text(
                  item.nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _lista(AppState app, List<StreamItem> items) => ListView.separated(
    padding: const EdgeInsets.all(12),
    itemCount: items.length,
    separatorBuilder: (_, _) => const SizedBox(height: 6),
    itemBuilder: (context, index) {
      final item = items[index];
      return Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _abrir(app, item),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 66,
                    height: 96,
                    child: ImagenRed(
                      url: item.imagen,
                      icono: mostrarSeries ? Icons.tv : Icons.movie,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.nombre,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      if (item.rating != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.star,
                              color: Paleta.ambar,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text(item.rating!),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Paleta.tenue),
              ],
            ),
          ),
        ),
      );
    },
  );

  Future<void> _abrir(AppState app, StreamItem item) async {
    final api = app.xtream;
    if (api == null) return;
    if (!widget.soloCanales && mostrarSeries) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SerieScreen(serie: item, api: api, app: app),
        ),
      );
    } else {
      if (!await app.antesDeReproducir(item.nombre) ||
          !mounted ||
          app.xtream != api) {
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlayerScreen(
            item: item,
            esPelicula: !widget.soloCanales,
            api: api,
            app: app,
          ),
        ),
      );
    }
  }

  void _mostrarOpciones() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Paleta.tarjeta,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, actualizar) => SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 30),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ordenar ${mostrarSeries ? 'series' : 'películas'}',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Se aplica a todas las categorías de esta sección',
                    style: TextStyle(color: Paleta.tenue),
                  ),
                  const SizedBox(height: 18),
                  for (final opcion in OrdenCatalogo.values)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      tileColor: orden == opcion ? Paleta.turquesa : null,
                      leading: Icon(
                        opcion.icono,
                        color: orden == opcion ? Paleta.fondo : Paleta.tenue,
                      ),
                      title: Text(
                        opcion.etiqueta,
                        style: TextStyle(
                          color: orden == opcion ? Paleta.fondo : Paleta.texto,
                        ),
                      ),
                      trailing: orden == opcion
                          ? const Icon(Icons.check, color: Paleta.fondo)
                          : null,
                      onTap: () {
                        _cambiarOrden(opcion);
                        actualizar(() {});
                      },
                    ),
                  const SizedBox(height: 18),
                  const Text(
                    'VISTA',
                    style: TextStyle(
                      color: Paleta.tenue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _botonVista('Cuadrícula', true, actualizar),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: _botonVista('Lista', false, actualizar)),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'TAMAÑO DE LOS PÓSTERES',
                    style: TextStyle(
                      color: Paleta.tenue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Slider(
                    value: posterSize,
                    min: 88,
                    max: 220,
                    activeColor: Paleta.turquesa,
                    label: '${posterSize.round()} px',
                    divisions: 22,
                    onChanged: (valor) {
                      setState(() => posterSize = valor);
                      actualizar(() {});
                    },
                  ),
                  const Text(
                    'Mueve a la izquierda para ver más pósteres; a la derecha para verlos más grandes.',
                    style: TextStyle(color: Paleta.tenue, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _botonVista(String label, bool grid, StateSetter actualizar) =>
      OutlinedButton(
        onPressed: () {
          setState(() => cuadricula = grid);
          actualizar(() {});
        },
        style: OutlinedButton.styleFrom(
          foregroundColor: cuadricula == grid ? Paleta.turquesa : Paleta.tenue,
          side: BorderSide(
            color: cuadricula == grid ? Paleta.turquesa : Paleta.borde,
          ),
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
        child: Text(label),
      );
}
