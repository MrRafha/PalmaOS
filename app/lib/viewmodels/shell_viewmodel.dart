import 'dart:async';
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/foundation.dart';

import '../models/app_interno.dart';
import '../models/gesture_command.dart';
import '../services/cursor_mapper.dart' show coverParaTela;
import 'gesture_viewmodel.dart';

/// Algo na tela que o cursor pode destacar e clicar (ver `HoverTarget`).
abstract interface class AlvoHover {
  /// Área em coordenadas globais da tela; `null` se não está visível.
  Rect? get area;
  void acionar();
}

/// Tela que quer receber gestos além do clique: trocar página, arrastar ou
/// tratar o voltar (por exemplo, fechar a foto aberta antes de fechar o
/// app). A tela registra ao aparecer e remove ao sair; vale a mais recente
/// que tiver o callback.
class ReceptorGestos {
  const ReceptorGestos({this.aoPaginar, this.aoArrastar, this.aoVoltar});

  /// +1 = próxima, −1 = anterior.
  final void Function(int direcao)? aoPaginar;

  /// Deslocamento em unidades de tela normalizadas (0–1).
  final void Function(Offset delta)? aoArrastar;

  /// Devolve `true` se tratou o voltar; `false` deixa o shell fechar o app.
  final bool Function()? aoVoltar;
}

/// Estado do shell: apps abertos, página da home, cursor, alvo em foco e o
/// destino de cada comando de gesto.
class ShellViewModel extends ChangeNotifier {
  /// [aoMudarModo] faz os efeitos fora da interface (orientação, câmera,
  /// tela ligada); fica de fora nos testes.
  ShellViewModel({this._aoMudarModo});

  final Future<void> Function(ModoShell)? _aoMudarModo;

  /// Limites dos ajustes do modo óculos (pixels lógicos).
  static const double margemMaxima = 80;
  static const double ajusteIpdMaximo = 60;

  static const int appsPorPagina = 4;
  static int get numPaginas =>
      (AppInterno.values.length / appsPorPagina).ceil();

  final List<AppInterno> _pilha = [];
  final List<AlvoHover> _alvos = [];
  final List<ReceptorGestos> _receptores = [];

  int _paginaHome = 0;
  ModoShell _modo = ModoShell.suporte;
  Offset? _cursorTela;
  AlvoHover? _emFoco;
  GestureCommand? _ultimoComando;
  int _sequenciaComando = 0;

  GestureViewModel? _gestos;
  StreamSubscription<GestureCommand>? _assinatura;

  /// Tamanho da área de um olho (a tela inteira no modo suporte),
  /// atualizado pelo `ShellView`.
  Size tamanhoTela = Size.zero;

  /// Canto superior esquerdo do olho principal (o esquerdo) na tela. É nele
  /// que os alvos se registram e o clique é testado.
  Offset origemOlho = Offset.zero;

  double _margemOlho = 24;
  double _ajusteIpd = 0;

  /// Espaço em volta de cada olho no modo óculos.
  double get margemOlho => _margemOlho;

  /// Afasta (positivo) ou aproxima (negativo) as duas metades do centro,
  /// para cada imagem ficar no centro da lente.
  double get ajusteIpd => _ajusteIpd;

  AppInterno? get appAtual => _pilha.isEmpty ? null : _pilha.last;
  bool get naHome => _pilha.isEmpty;
  int get paginaHome => _paginaHome;
  ModoShell get modo => _modo;

  /// Cursor em pixels da tela (no olho principal); `null` = sem cursor.
  Offset? get cursorTela => _cursorTela;
  AlvoHover? get emFoco => _emFoco;

  /// Cursor relativo ao canto do olho: igual nos dois olhos.
  Offset? get cursorLocal => _cursorTela == null ? null : _cursorTela! - origemOlho;

  /// Área do alvo em foco relativa ao canto do olho, para o outro olho
  /// destacar o alvo equivalente.
  Rect? get focoLocal => _emFoco?.area?.shift(-origemOlho);
  bool get oculos => _modo == ModoShell.oculos;

  /// Último comando e um número que muda a cada comando (para animar o
  /// feedback mesmo quando o comando se repete).
  GestureCommand? get ultimoComando => _ultimoComando;
  int get sequenciaComando => _sequenciaComando;

  /// Liga o shell ao motor de gestos.
  void conectar(GestureViewModel gestos) {
    _gestos = gestos;
    gestos.addListener(_aoMudarGestos);
    _assinatura = gestos.comandos.listen(receberComando);
  }

  void _aoMudarGestos() {
    final gestos = _gestos;
    final c = gestos?.cursor;
    atualizarCursor(
      c == null || gestos == null || tamanhoTela.isEmpty
          ? null
          // Mesmo corte do fundo de câmera: o cursor fica sobre o dedo.
          : coverParaTela(c, gestos.tamanhoImagem, tamanhoTela) + origemOlho,
    );
  }

  // ---------- navegação ----------

  void abrir(AppInterno app) {
    if (appAtual == app) return;
    _pilha.add(app);
    _emFoco = null;
    notifyListeners();
  }

  /// Comando voltar: a tela atual pode tratar (ex.: fechar a foto); senão
  /// fecha o app. Na home não faz nada.
  void voltar() {
    for (final r in _receptores.reversed) {
      if (r.aoVoltar case final aoVoltar?) {
        if (aoVoltar()) return;
        break;
      }
    }
    if (_pilha.isEmpty) return;
    _pilha.removeLast();
    _emFoco = null;
    notifyListeners();
  }

  void inicio() {
    if (_pilha.isEmpty) return;
    _pilha.clear();
    _emFoco = null;
    notifyListeners();
  }

  void irParaPaginaHome(int pagina) {
    final p = pagina.clamp(0, numPaginas - 1);
    if (p == _paginaHome) return;
    _paginaHome = p;
    notifyListeners();
  }

  Future<void> definirModo(ModoShell modo) async {
    if (modo == _modo) return;
    _modo = modo;
    _emFoco = null;
    _cursorTela = null;
    notifyListeners();
    await _aoMudarModo?.call(modo);
  }

  /// Saída de emergência (punho 3 s ou botão de volume).
  void sairDoModoOculos() {
    if (oculos) definirModo(ModoShell.suporte);
  }

  void definirMargemOlho(double v) {
    _margemOlho = v.clamp(0, margemMaxima);
    notifyListeners();
  }

  void definirAjusteIpd(double v) {
    _ajusteIpd = v.clamp(-ajusteIpdMaximo, ajusteIpdMaximo);
    notifyListeners();
  }

  // ---------- alvos e receptores ----------

  void registrarAlvo(AlvoHover alvo) => _alvos.add(alvo);

  void removerAlvo(AlvoHover alvo) {
    _alvos.remove(alvo);
    if (identical(_emFoco, alvo)) _emFoco = null;
  }

  void registrarReceptor(ReceptorGestos r) => _receptores.add(r);
  void removerReceptor(ReceptorGestos r) => _receptores.remove(r);

  /// Troca um receptor mantendo a posição dele na pilha.
  void substituirReceptor(ReceptorGestos antigo, ReceptorGestos novo) {
    final i = _receptores.indexOf(antigo);
    if (i < 0) {
      _receptores.add(novo);
    } else {
      _receptores[i] = novo;
    }
  }

  /// Atualiza o cursor (pixels da tela) e o alvo em foco: o menor alvo que
  /// contém o cursor.
  void atualizarCursor(Offset? cursor) {
    if (gestosPausados) cursor = null;
    _cursorTela = cursor;
    _emFoco = cursor == null ? null : alvoEm(cursor);
    notifyListeners();
  }

  @visibleForTesting
  AlvoHover? alvoEm(Offset ponto) {
    AlvoHover? melhor;
    double menorArea = double.infinity;
    for (final alvo in _alvos) {
      final r = alvo.area;
      if (r == null || !r.contains(ponto)) continue;
      final a = r.width * r.height;
      if (a < menorArea) {
        melhor = alvo;
        menorArea = a;
      }
    }
    return melhor;
  }

  // ---------- comandos ----------

  /// `true` quando o app aberto pede para ignorar os gestos.
  bool get gestosPausados => appAtual?.pausaGestos ?? false;

  void receberComando(GestureCommand comando) {
    if (comando is SairOculos) {
      // Vale até nos apps que pausam os gestos: é a saída de emergência.
      if (oculos) {
        sairDoModoOculos();
        _registrarFeedback(comando);
      }
      return;
    }
    if (gestosPausados) return;
    switch (comando) {
      case Clicar():
        final cursor = _cursorTela;
        (cursor == null ? null : alvoEm(cursor))?.acionar();
      case Voltar():
        voltar();
      case Inicio():
        inicio();
      case ProximaPagina():
        _paginar(1);
      case PaginaAnterior():
        _paginar(-1);
      case Arrastar(:final delta):
        for (final r in _receptores.reversed) {
          if (r.aoArrastar case final f?) {
            f(delta);
            break;
          }
        }
        return; // sem feedback: chega a cada frame
      case InicioArrasto() || FimArrasto() || SairOculos():
        break;
    }
    _registrarFeedback(comando);
  }

  void _registrarFeedback(GestureCommand comando) {
    _ultimoComando = comando;
    _sequenciaComando++;
    notifyListeners();
  }

  void _paginar(int direcao) {
    for (final r in _receptores.reversed) {
      if (r.aoPaginar case final f?) {
        f(direcao);
        return;
      }
    }
  }

  @override
  void dispose() {
    _gestos?.removeListener(_aoMudarGestos);
    _assinatura?.cancel();
    super.dispose();
  }
}
