import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart';

/// Fotos do aparelho (`photo_manager`) e qual está aberta em tela cheia.
class GaleriaViewModel extends ChangeNotifier {
  /// Só fotos (o padrão do `photo_manager` pede também vídeos).
  static const permissaoFotos = PermissionRequestOption(
    androidPermission: AndroidPermission(
      type: RequestType.image,
      mediaLocation: false,
    ),
  );

  /// Quantas fotos recentes carregar.
  static const int limite = 200;

  List<AssetEntity> _fotos = const [];
  bool _carregando = false;
  String? _erro;
  int? _aberta;
  bool _liberado = false;

  final Map<String, Future<Uint8List?>> _miniaturas = {};
  final Map<String, Future<Uint8List?>> _grandes = {};

  List<AssetEntity> get fotos => _fotos;
  bool get carregando => _carregando;
  String? get erro => _erro;

  /// Índice da foto aberta em tela cheia; `null` = grade.
  int? get aberta => _aberta;

  double _rolagem = 0;

  /// Rolagem da grade em pixels. Fica aqui para as duas cópias da galeria
  /// (uma por olho no modo óculos) rolarem juntas.
  double get rolagem => _rolagem;

  void definirRolagem(double v) {
    if ((v - _rolagem).abs() < 0.5) return;
    _rolagem = v;
    _notificar();
  }

  Future<void> carregar() async {
    _carregando = true;
    _erro = null;
    _notificar();
    try {
      final permissao = await PhotoManager.requestPermissionExtend(
        requestOption: permissaoFotos,
      );
      if (!permissao.hasAccess) {
        _erro = 'Sem permissão para ver as fotos. Libere nas configurações.';
        return;
      }
      final albuns = await PhotoManager.getAssetPathList(
        type: RequestType.image,
        onlyAll: true,
      );
      _fotos = albuns.isEmpty
          ? const []
          : await albuns.first.getAssetListPaged(page: 0, size: limite);
    } catch (e) {
      _erro = 'Erro ao carregar as fotos: $e';
    } finally {
      _carregando = false;
      _notificar();
    }
  }

  Future<Uint8List?> miniatura(AssetEntity foto) => _miniaturas.putIfAbsent(
    foto.id,
    () => foto.thumbnailDataWithSize(const ThumbnailSize.square(300)),
  );

  /// Imagem para a tela cheia. Guarda só as últimas, para não estourar a
  /// memória ao passar muitas fotos.
  Future<Uint8List?> imagemGrande(AssetEntity foto) {
    final existente = _grandes.remove(foto.id);
    final futuro =
        existente ??
        foto.thumbnailDataWithSize(const ThumbnailSize(1080, 1920));
    _grandes[foto.id] = futuro; // reinsere no fim (mais recente)
    while (_grandes.length > 5) {
      _grandes.remove(_grandes.keys.first);
    }
    return futuro;
  }

  void abrir(int indice) {
    if (indice < 0 || indice >= _fotos.length) return;
    _aberta = indice;
    _notificar();
  }

  void fechar() {
    if (_aberta == null) return;
    _aberta = null;
    _notificar();
  }

  /// Avança (+1) ou volta (−1) a foto aberta.
  void passar(int direcao) {
    final atual = _aberta;
    if (atual == null) return;
    abrir((atual + direcao).clamp(0, _fotos.length - 1));
  }

  void _notificar() {
    if (!_liberado) notifyListeners();
  }

  @override
  void dispose() {
    _liberado = true;
    super.dispose();
  }
}
