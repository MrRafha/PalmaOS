import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart' show AssetEntity;
import 'package:provider/provider.dart';

import '../../viewmodels/galeria_viewmodel.dart';
import '../../viewmodels/shell_viewmodel.dart';
import '../widgets/hover_target.dart';
import '../widgets/olho.dart';

/// Galeria: grade de fotos (arrastar rola) e foto em tela cheia (deslizar
/// troca a foto, voltar fecha).
class GaleriaView extends StatefulWidget {
  const GaleriaView({super.key});

  @override
  State<GaleriaView> createState() => _GaleriaViewState();
}

class _GaleriaViewState extends State<GaleriaView> {
  late final GaleriaViewModel _galeria = context.read<GaleriaViewModel>();
  final ScrollController _rolagem = ScrollController();

  late final ReceptorGestos _receptor = ReceptorGestos(
    aoPaginar: (d) {
      if (_galeria.aberta != null) {
        _galeria.passar(d);
      } else {
        _rolarPor(d * _alturaTela() * 0.8);
      }
    },
    // Arrastar para cima mostra as fotos de baixo, como no toque.
    aoArrastar: (delta) => _rolarPor(-delta.dy * _alturaTela() * 1.5),
    aoVoltar: () {
      if (_galeria.aberta == null) return false;
      _galeria.fechar();
      return true;
    },
  );

  double _alturaTela() => MediaQuery.sizeOf(context).height;

  void _rolarPor(double dy) {
    if (!_rolagem.hasClients) return;
    final p = _rolagem.position;
    _galeria.definirRolagem((p.pixels + dy).clamp(0, p.maxScrollExtent));
  }

  @override
  void initState() {
    super.initState();
    // Rolagem pelo toque também vai para o viewmodel (o outro olho segue).
    _rolagem.addListener(() {
      if (Olho.primarioSemDependencia(context)) {
        _galeria.definirRolagem(_rolagem.offset);
      }
    });
  }

  /// Leva a grade até a rolagem do viewmodel (gesto ou o outro olho).
  void _seguirRolagem(double alvo) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_rolagem.hasClients) return;
      final p = _rolagem.position;
      final destino = alvo.clamp(0.0, p.maxScrollExtent);
      if ((p.pixels - destino).abs() > 0.5) _rolagem.jumpTo(destino);
    });
  }

  @override
  void dispose() {
    _rolagem.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final galeria = context.watch<GaleriaViewModel>();
    final aberta = galeria.aberta;
    if (aberta == null) _seguirRolagem(galeria.rolagem);
    return ReceptorDeGestos(
      receptor: _receptor,
      child: aberta != null
          ? _FotoAberta(galeria: galeria, indice: aberta)
          : Scaffold(
              appBar: AppBar(title: const Text('Galeria')),
              body: switch (galeria) {
                GaleriaViewModel(carregando: true) => const Center(
                  child: CircularProgressIndicator(),
                ),
                GaleriaViewModel(:final erro?) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(erro, textAlign: TextAlign.center),
                  ),
                ),
                GaleriaViewModel(fotos: []) => const Center(
                  child: Text('Nenhuma foto no aparelho.'),
                ),
                _ => GridView.builder(
                  controller: _rolagem,
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 140),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: galeria.fotos.length,
                  itemBuilder: (context, i) => HoverTarget(
                    raio: 8,
                    aoAcionar: () => galeria.abrir(i),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _Imagem(
                        futuro: galeria.miniatura(galeria.fotos[i]),
                        ajuste: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              },
            ),
    );
  }
}

class _FotoAberta extends StatelessWidget {
  const _FotoAberta({required this.galeria, required this.indice});

  final GaleriaViewModel galeria;
  final int indice;

  @override
  Widget build(BuildContext context) {
    final AssetEntity foto = galeria.fotos[indice];
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            // Toque: deslizar troca a foto.
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() > 200) galeria.passar(v < 0 ? 1 : -1);
            },
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: _Imagem(
                key: ValueKey(foto.id),
                futuro: galeria.imagemGrande(foto),
                ajuste: BoxFit.contain,
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: SafeArea(
              child: Row(
                children: [
                  _BotaoRedondo(
                    icone: Icons.chevron_left,
                    aoAcionar: indice > 0 ? () => galeria.passar(-1) : null,
                  ),
                  Expanded(
                    child: Text(
                      '${indice + 1} / ${galeria.fotos.length}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                  _BotaoRedondo(icone: Icons.close, aoAcionar: galeria.fechar),
                  const SizedBox(width: 12),
                  _BotaoRedondo(
                    icone: Icons.chevron_right,
                    aoAcionar: indice < galeria.fotos.length - 1
                        ? () => galeria.passar(1)
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BotaoRedondo extends StatelessWidget {
  const _BotaoRedondo({required this.icone, required this.aoAcionar});

  final IconData icone;
  final VoidCallback? aoAcionar;

  @override
  Widget build(BuildContext context) {
    return HoverTarget(
      raio: 36,
      aoAcionar: aoAcionar,
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: aoAcionar == null ? Colors.white10 : Colors.white24,
        ),
        child: Icon(icone, size: 40),
      ),
    );
  }
}

class _Imagem extends StatelessWidget {
  const _Imagem({super.key, required this.futuro, required this.ajuste});

  final Future<Uint8List?> futuro;
  final BoxFit ajuste;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: futuro,
      builder: (context, s) => switch (s.data) {
        final bytes? => Image.memory(bytes, fit: ajuste, gaplessPlayback: true),
        null when s.connectionState == ConnectionState.done => const Icon(
          Icons.broken_image,
        ),
        null => const ColoredBox(color: Colors.white10),
      },
    );
  }
}
