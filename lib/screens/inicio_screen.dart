import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../models.dart';
import '../services/historial_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import 'player_screen.dart';
import 'serie_screen.dart';

class InicioScreen extends StatelessWidget {
  const InicioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final recientes = app.historial.registros
        .where(app.progresoVisible)
        .toList();
    final peliculasVisibles = app.itemsVisibles(app.peliculas);
    final seriesVisibles = app.itemsVisibles(app.series);
    final peliculas = recientes
        .where((e) => e.tipo == TipoProgreso.pelicula)
        .toList();
    final series = recientes
        .where((e) => e.tipo == TipoProgreso.episodio)
        .toList();
    final nombre = app.modoInvitado
        ? 'invitado'
        : app.acceso?.nombre.trim().isNotEmpty == true
        ? app.acceso!.nombre
        : app.usuario;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Text(
          'Hola, $nombre',
          style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'Tu entretenimiento, justo donde lo dejaste.',
          style: TextStyle(color: Paleta.tenue),
        ),
        const SizedBox(height: 26),
        _titulo('Seguir viendo', recientes.length),
        const SizedBox(height: 12),
        if (recientes.isEmpty)
          _vacio(app)
        else
          SizedBox(
            height: 238,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: recientes.length.clamp(0, 12),
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) =>
                  _tarjetaContinuar(context, app, recientes[index]),
            ),
          ),
        if (peliculas.isNotEmpty) ...[
          const SizedBox(height: 28),
          _titulo('Seguir viendo películas', peliculas.length),
          const SizedBox(height: 12),
          _filaPosteres(
            context,
            peliculas,
            (progreso) => _continuar(context, app, progreso),
          ),
        ],
        if (series.isNotEmpty) ...[
          const SizedBox(height: 28),
          _titulo('Seguir viendo series', series.length),
          const SizedBox(height: 12),
          _filaPosteres(
            context,
            series,
            (progreso) => _continuar(context, app, progreso),
          ),
        ],
        if (peliculasVisibles.isNotEmpty) ...[
          const SizedBox(height: 30),
          _titulo('Películas para descubrir', null),
          const SizedBox(height: 12),
          _filaDescubrir(
            context,
            app,
            peliculasVisibles.take(12).toList(),
            false,
          ),
        ],
        if (seriesVisibles.isNotEmpty) ...[
          const SizedBox(height: 30),
          _titulo('Series para descubrir', null),
          const SizedBox(height: 12),
          _filaDescubrir(context, app, seriesVisibles.take(12).toList(), true),
        ],
      ],
    );
  }

  Widget _titulo(String texto, int? cantidad) => Row(
    children: [
      Flexible(
        child: Text(
          texto,
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
        ),
      ),
      if (cantidad != null)
        Padding(
          padding: const EdgeInsets.only(left: 7),
          child: Text('$cantidad', style: const TextStyle(color: Paleta.tenue)),
        ),
    ],
  );

  Widget _vacio(AppState app) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: Paleta.tarjeta,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Paleta.borde),
    ),
    child: Column(
      children: [
        const Icon(Icons.play_circle_outline, color: Paleta.turquesa, size: 46),
        const SizedBox(height: 10),
        const Text(
          'Todavía no tienes títulos a medias',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        const Text(
          'Cuando empieces una película o serie, aparecerá aquí.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Paleta.tenue),
        ),
        const SizedBox(height: 14),
        OutlinedButton(
          onPressed: () => app.cambiarSeccion(2),
          child: const Text('Explorar biblioteca'),
        ),
      ],
    ),
  );

  Widget _tarjetaContinuar(
    BuildContext context,
    AppState app,
    Progreso progreso,
  ) => SizedBox(
    width: 280,
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _continuar(context, app, progreso),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: ImagenRed(
                    url: progreso.imagen,
                    icono: Icons.play_circle,
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: LinearProgressIndicator(
                    value: progreso.fraccion,
                    minHeight: 5,
                    color: Paleta.turquesa,
                    backgroundColor: Paleta.borde,
                  ),
                ),
                const Center(
                  child: Icon(
                    Icons.play_circle_fill,
                    color: Colors.white,
                    size: 46,
                    shadows: [Shadow(blurRadius: 12, color: Colors.black)],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            progreso.tipo == TipoProgreso.episodio
                ? '${progreso.serieNombre ?? 'Serie'} · ${progreso.titulo}'
                : progreso.titulo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          Text(
            _restante(progreso.restante),
            style: const TextStyle(color: Paleta.tenue),
          ),
        ],
      ),
    ),
  );

  Widget _filaPosteres(
    BuildContext context,
    List<Progreso> lista,
    void Function(Progreso) abrir,
  ) => SizedBox(
    height: 252,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: lista.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (context, index) {
        final progreso = lista[index];
        return SizedBox(
          width: 132,
          child: InkWell(
            onTap: () => abrir(progreso),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: ImagenRed(
                          url: progreso.imagen,
                          icono: Icons.movie,
                          fit: BoxFit.contain,
                        ),
                      ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: LinearProgressIndicator(
                          value: progreso.fraccion,
                          minHeight: 4,
                          color: Paleta.turquesa,
                          backgroundColor: Paleta.borde,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  progreso.tipo == TipoProgreso.episodio
                      ? progreso.serieNombre ?? progreso.titulo
                      : progreso.titulo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _filaDescubrir(
    BuildContext context,
    AppState app,
    List<StreamItem> lista,
    bool esSerie,
  ) => SizedBox(
    height: 230,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: lista.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (context, index) {
        final item = lista[index];
        return SizedBox(
          width: 126,
          child: InkWell(
            onTap: () async {
              final api = app.xtream;
              if (api == null) return;
              if (!esSerie &&
                  (!await app.antesDeReproducir(item.nombre) ||
                      !context.mounted ||
                      app.xtream != api)) {
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => esSerie
                      ? SerieScreen(serie: item, api: api, app: app)
                      : PlayerScreen(
                          item: item,
                          esPelicula: true,
                          api: api,
                          app: app,
                        ),
                ),
              );
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ImagenRed(
                      url: item.imagen,
                      icono: esSerie ? Icons.tv : Icons.movie,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Text(item.nombre, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        );
      },
    ),
  );

  Future<void> _continuar(
    BuildContext context,
    AppState app,
    Progreso progreso,
  ) async {
    final api = app.xtream;
    if (api == null) return;
    if (!await app.antesDeReproducir(progreso.titulo) ||
        !context.mounted ||
        app.xtream != api) {
      return;
    }
    final esEpisodio = progreso.tipo == TipoProgreso.episodio;
    final item = StreamItem(
      id: esEpisodio ? progreso.serieId ?? '' : progreso.id,
      nombre: esEpisodio ? progreso.serieNombre ?? 'Serie' : progreso.titulo,
      imagen: progreso.imagen,
      categoriaId: '',
      extension: progreso.extension,
      rating: null,
    );
    final episodio = esEpisodio
        ? Episodio(
            id: progreso.id,
            titulo: progreso.titulo,
            temporada: progreso.temporada ?? 0,
            numero: progreso.numero ?? 0,
            extension: progreso.extension,
            imagen: progreso.imagen,
          )
        : null;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerScreen(
          item: item,
          episodio: episodio,
          esPelicula: true,
          api: api,
          app: app,
        ),
      ),
    );
  }

  String _restante(Duration duracion) {
    final horas = duracion.inHours;
    final minutos = duracion.inMinutes.remainder(60);
    if (duracion == Duration.zero) return 'Continuar reproducción';
    return horas > 0
        ? '$horas h ${minutos.toString().padLeft(2, '0')} min restantes'
        : '$minutos min restantes';
  }
}
