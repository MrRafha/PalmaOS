import 'dart:ui' show Offset, Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:palmaos/models/app_interno.dart';
import 'package:palmaos/models/gesture_command.dart';
import 'package:palmaos/viewmodels/shell_viewmodel.dart';

class AlvoFalso implements AlvoHover {
  AlvoFalso(this.area);

  @override
  final Rect? area;
  int acionado = 0;

  @override
  void acionar() => acionado++;
}

void main() {
  late ShellViewModel shell;
  setUp(() => shell = ShellViewModel());

  test('clicar aciona o alvo sob o cursor (o menor, se houver dois)', () {
    final grande = AlvoFalso(const Rect.fromLTWH(0, 0, 400, 400));
    final pequeno = AlvoFalso(const Rect.fromLTWH(100, 100, 80, 80));
    shell
      ..registrarAlvo(grande)
      ..registrarAlvo(pequeno)
      ..atualizarCursor(const Offset(120, 120));
    expect(shell.emFoco, same(pequeno));

    shell.receberComando(const Clicar());
    expect(pequeno.acionado, 1);
    expect(grande.acionado, 0);
  });

  test('clicar sem cursor ou fora dos alvos não faz nada', () {
    final alvo = AlvoFalso(const Rect.fromLTWH(0, 0, 50, 50));
    shell
      ..registrarAlvo(alvo)
      ..receberComando(const Clicar())
      ..atualizarCursor(const Offset(300, 300))
      ..receberComando(const Clicar());
    expect(alvo.acionado, 0);
  });

  test('voltar fecha o app atual; na home não faz nada', () {
    shell.receberComando(const Voltar());
    expect(shell.naHome, isTrue);

    shell
      ..abrir(AppInterno.galeria)
      ..abrir(AppInterno.camera);
    shell.receberComando(const Voltar());
    expect(shell.appAtual, AppInterno.galeria);
    shell.receberComando(const Voltar());
    expect(shell.naHome, isTrue);
  });

  test('o app pode tratar o voltar antes de fechar (foto aberta)', () {
    var fotoAberta = true;
    shell
      ..abrir(AppInterno.galeria)
      ..registrarReceptor(
        ReceptorGestos(
          aoVoltar: () {
            if (!fotoAberta) return false;
            fotoAberta = false;
            return true;
          },
        ),
      );
    shell.receberComando(const Voltar());
    expect(fotoAberta, isFalse);
    expect(shell.appAtual, AppInterno.galeria);
    shell.receberComando(const Voltar());
    expect(shell.naHome, isTrue);
  });

  test('na coleta os gestos são ignorados (a mão aberta não fecha)', () {
    shell
      ..abrir(AppInterno.coleta)
      ..receberComando(const Voltar())
      ..receberComando(const Inicio())
      ..atualizarCursor(const Offset(10, 10));
    expect(shell.appAtual, AppInterno.coleta);
    expect(shell.cursorTela, isNull);
    shell.voltar(); // botão voltar do Android continua valendo
    expect(shell.naHome, isTrue);
  });

  test('modo óculos: punho 3 s sai, inclusive com gestos pausados', () async {
    final modos = <ModoShell>[];
    final s = ShellViewModel(aoMudarModo: (m) async => modos.add(m));
    s.receberComando(const SairOculos()); // no suporte não faz nada
    expect(modos, isEmpty);

    await s.definirModo(ModoShell.oculos);
    s
      ..abrir(AppInterno.coleta)
      ..receberComando(const SairOculos());
    await Future<void>.delayed(Duration.zero);
    expect(s.modo, ModoShell.suporte);
    expect(modos, [ModoShell.oculos, ModoShell.suporte]);
  });

  test('cursor e foco locais descontam a origem do olho', () {
    final alvo = AlvoFalso(const Rect.fromLTWH(110, 50, 40, 40));
    shell
      ..origemOlho = const Offset(100, 20)
      ..registrarAlvo(alvo)
      ..atualizarCursor(const Offset(120, 60));
    expect(shell.cursorLocal, const Offset(20, 40));
    expect(shell.focoLocal, const Rect.fromLTWH(10, 30, 40, 40));
  });

  test('inicio volta para a home de qualquer lugar', () {
    shell
      ..abrir(AppInterno.galeria)
      ..abrir(AppInterno.laboratorio)
      ..receberComando(const Inicio());
    expect(shell.naHome, isTrue);
  });

  test('troca de página e arrasto vão para o receptor mais recente', () {
    final paginas = <String>[];
    final arrastos = <Offset>[];
    final home = ReceptorGestos(aoPaginar: (d) => paginas.add('home $d'));
    final galeria = ReceptorGestos(
      aoPaginar: (d) => paginas.add('galeria $d'),
      aoArrastar: arrastos.add,
    );
    shell
      ..registrarReceptor(home)
      ..receberComando(const ProximaPagina())
      ..registrarReceptor(galeria)
      ..receberComando(const PaginaAnterior())
      ..receberComando(const Arrastar(Offset(0, 0.1)));
    shell
      ..removerReceptor(galeria)
      ..receberComando(const ProximaPagina());
    expect(paginas, ['home 1', 'galeria -1', 'home 1']);
    expect(arrastos, [const Offset(0, 0.1)]);
  });

  test('cada comando gera feedback (sequência muda), menos arrastar', () {
    shell.receberComando(const Voltar());
    expect(shell.ultimoComando, isA<Voltar>());
    final seq = shell.sequenciaComando;
    shell.receberComando(const Arrastar(Offset(0.1, 0)));
    expect(shell.sequenciaComando, seq);
    shell.receberComando(const Voltar());
    expect(shell.sequenciaComando, seq + 1);
  });
}
