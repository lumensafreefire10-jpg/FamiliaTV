import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../models.dart';
import '../services/xtream_service.dart';
import '../services/historial_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import 'player_screen.dart';

class SerieScreen extends StatefulWidget {
  const SerieScreen({
    super.key,
    required this.serie,
    required this.api,
    required this.app,
  });
  final StreamItem serie;
  final XtreamService api;
  final AppState app;
  @override
  State<SerieScreen> createState() => _SerieScreenState();
}

class _SerieScreenState extends State<SerieScreen> {
  List<Episodio> episodios = [];
  int? temporada;
  bool cargando = true;
  bool error = false;
  bool cerrando = false;

  @override
  void initState() {
    super.initState();
    widget.app.addListener(_verificarAcceso);
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      cargando = true;
      error = false;
    });
    try {
      final lista = await widget.api.episodios(widget.serie.id);
      if (!mounted) return;
      setState(() {
        episodios = lista;
        temporada = lista.isEmpty ? null : lista.first.temporada;
        cargando = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          cargando = false;
          error = true;
        });
      }
    }
  }

  void _verificarAcceso() {
    if (!mounted || cerrando) return;
    if (widget.app.pantalla == Pantalla.bloqueado ||
        widget.app.pantalla == Pantalla.cuentaEnUso ||
        widget.app.pantalla == Pantalla.sinListas ||
        widget.app.pantalla == Pantalla.login ||
        widget.app.xtream != widget.api) {
      cerrando = true;
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  void dispose() {
    widget.app.removeListener(_verificarAcceso);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final temporadas = episodios.map((e) => e.temporada).toSet().toList()
      ..sort();
    final visibles = episodios.where((e) => e.temporada == temporada).toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.serie.nombre)),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 110,
                      height: 165,
                      child: ImagenRed(
                        url: widget.serie.imagen,
                        icono: Icons.tv,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.serie.nombre,
                          style: const TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (widget.serie.rating != null)
                          Row(
                            children: [
                              const Icon(
                                Icons.star,
                                color: Paleta.ambar,
                                size: 18,
                              ),
                              const SizedBox(width: 4),
                              Text(widget.serie.rating!),
                            ],
                          ),
                        const SizedBox(height: 10),
                        Text(
                          '${episodios.length} episodios',
                          style: const TextStyle(color: Paleta.tenue),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (cargando)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (error)
            SliverFillRemaining(child: AvisoError(reintentar: _cargar))
          else if (episodios.isEmpty)
            const SliverFillRemaining(
              child: Center(
                child: Text(
                  'Esta serie aún no tiene episodios disponibles.',
                  style: TextStyle(color: Paleta.tenue),
                ),
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  children: [
                    for (final numero in temporadas)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Text('Temporada $numero'),
                          selected: temporada == numero,
                          selectedColor: Paleta.turquesa.withValues(alpha: .18),
                          onSelected: (_) => setState(() => temporada = numero),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
              sliver: SliverList.builder(
                itemCount: visibles.length,
                itemBuilder: (context, index) {
                  final episodio = visibles[index];
                  final progreso = app.historial.buscar(
                    TipoProgreso.episodio,
                    episodio.id,
                  );
                  return Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () async {
                        if (!await widget.app.antesDeReproducir(
                              episodio.titulo.isEmpty
                                  ? widget.serie.nombre
                                  : episodio.titulo,
                            ) ||
                            !context.mounted ||
                            widget.app.xtream != widget.api) {
                          return;
                        }
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PlayerScreen(
                              item: widget.serie,
                              episodio: episodio,
                              esPelicula: true,
                              api: widget.api,
                              app: widget.app,
                            ),
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 92,
                                height: 62,
                                child: ImagenRed(
                                  url: episodio.imagen ?? widget.serie.imagen,
                                  icono: Icons.tv,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    episodio.etiqueta,
                                    style: const TextStyle(
                                      color: Paleta.turquesa,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    episodio.titulo.isEmpty
                                        ? 'Episodio ${episodio.numero}'
                                        : episodio.titulo,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (progreso != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 5),
                                      child: LinearProgressIndicator(
                                        value: progreso.fraccion,
                                        color: Paleta.turquesa,
                                        backgroundColor: Paleta.borde,
                                        minHeight: 3,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.play_circle,
                              color: Paleta.turquesa,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
