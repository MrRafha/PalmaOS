import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:palmaos/models/gesture_command.dart';
import 'package:palmaos/models/hand_frame.dart';
import 'package:palmaos/models/hand_pose.dart';
import 'package:palmaos/services/cursor_mapper.dart';
import 'package:palmaos/services/gesture_state_machine.dart';
import 'package:palmaos/services/pose_classifier.dart';
import 'package:palmaos/services/pose_smoother.dart';
import 'package:palmaos/viewmodels/gesture_viewmodel.dart';
import 'package:palmaos/viewmodels/hand_tracking_viewmodel.dart';

/// Intervalo entre frames simulados (~30 fps).
const passo = Duration(milliseconds: 33);

/// Alimenta a máquina com frames simulados e junta os comandos.
class Simulador {
  final maquina = GestureStateMachine();
  final comandos = <GestureCommand>[];
  var agora = Duration.zero;

  /// [n] frames com a pose; [pulso]/[cursor] podem variar por frame.
  void frames(
    HandPose? pose,
    int n, {
    Offset Function(int i)? pulso,
    Offset Function(int i)? cursor,
  }) {
    for (var i = 0; i < n; i++) {
      comandos.addAll(
        maquina.atualizar(
          pose: pose,
          agora: agora,
          pulso: pulso?.call(i) ?? const Offset(0.5, 0.5),
          cursor: cursor?.call(i),
        ),
      );
      agora += passo;
    }
  }

  /// Frames durante [duracao].
  void durante(
    HandPose? pose,
    Duration duracao, {
    Offset Function(int i)? pulso,
  }) => frames(
    pose,
    (duracao.inMicroseconds / passo.inMicroseconds).ceil(),
    pulso: pulso,
  );

  List<String> get nomes => [for (final c in comandos) c.nome];
}

ResultadoPose resultado(HandPose pose, [double confianca = 0.95]) {
  final resto = (1 - confianca) / 4;
  return ResultadoPose(
    probabilidades: [
      for (final p in HandPose.values) p == pose ? confianca : resto,
    ],
  );
}

void main() {
  group('máquina de estados', () {
    test('apontar → pinça curta → apontar gera um clicar', () {
      final s = Simulador()
        ..frames(HandPose.apontar, 5)
        ..frames(HandPose.pinca, 6) // ~200 ms
        ..frames(HandPose.apontar, 10);
      expect(s.nomes, ['clicar']);
    });

    test('pinça longa gera inicioArrasto, arrastar e fimArrasto', () {
      final s = Simulador()
        ..frames(HandPose.apontar, 5)
        ..frames(
          HandPose.pinca,
          40, // ~1,3 s
          cursor: (i) => Offset(0.3 + i * 0.01, 0.5),
        )
        ..frames(HandPose.apontar, 5);
      expect(s.nomes.first, 'inicioArrasto');
      expect(s.nomes.last, 'fimArrasto');
      expect(s.nomes, isNot(contains('clicar')));
      final arrastos = s.comandos.whereType<Arrastar>().toList();
      expect(arrastos, isNotEmpty);
      for (final a in arrastos) {
        expect(a.delta.dx, closeTo(0.01, 1e-9));
      }
    });

    test('clique tolera "outro" e falha do detector ao abrir a pinça', () {
      final s = Simulador()
        ..frames(HandPose.apontar, 3)
        ..frames(HandPose.pinca, 5)
        ..frames(HandPose.outro, 3)
        ..frames(null, 2)
        ..frames(HandPose.apontar, 3);
      expect(s.nomes, ['clicar']);
    });

    test('clique tolera "punho" ao soltar a pinça', () {
      final s = Simulador()
        ..frames(HandPose.apontar, 3)
        ..frames(HandPose.pinca, 5)
        ..frames(HandPose.punho, 4)
        ..frames(HandPose.apontar, 3);
      expect(s.nomes, ['clicar']);
    });

    test('pinça que termina em outra pose, sem apontar, não clica', () {
      final s = Simulador()
        ..frames(HandPose.apontar, 3)
        ..frames(HandPose.pinca, 5)
        ..frames(HandPose.outro, 30)
        ..frames(HandPose.apontar, 3);
      expect(s.nomes, isEmpty);
    });

    test('pinça sem apontar antes não clica', () {
      final s = Simulador()
        ..frames(HandPose.pinca, 5)
        ..frames(HandPose.apontar, 5);
      expect(s.nomes, isEmpty);
    });

    test('mão aberta parada 1 s gera voltar, e só uma vez', () {
      final s = Simulador()
        ..durante(HandPose.aberta, const Duration(milliseconds: 900));
      expect(s.nomes, isEmpty);
      s.durante(HandPose.aberta, const Duration(seconds: 3));
      expect(s.nomes, ['voltar']);
    });

    test('punho 1,5 s gera inicio; punho 1 s não gera nada', () {
      final curto = Simulador()
        ..durante(HandPose.punho, const Duration(seconds: 1))
        ..frames(HandPose.outro, 5);
      expect(curto.nomes, isEmpty);

      final longo = Simulador()
        ..durante(HandPose.punho, const Duration(milliseconds: 1600))
        ..durante(HandPose.punho, const Duration(milliseconds: 1000));
      expect(longo.nomes, ['inicio']);

      // Segurando até 3 s também sai do modo óculos, uma vez só.
      longo.durante(HandPose.punho, const Duration(seconds: 3));
      expect(longo.nomes, ['inicio', 'sairOculos']);
    });

    test('deslize rápido para a esquerda gera proximaPagina; lento não', () {
      // 0,08 a cada 33 ms = 2,4 larguras/s
      final direita = Simulador()
        ..frames(HandPose.aberta, 3, pulso: (_) => const Offset(0.2, 0.5))
        ..frames(HandPose.aberta, 7, pulso: (i) => Offset(0.2 + i * 0.08, 0.5));
      expect(direita.nomes, ['paginaAnterior']);

      final esquerda = Simulador()
        ..frames(HandPose.aberta, 3, pulso: (_) => const Offset(0.8, 0.5))
        ..frames(HandPose.aberta, 7, pulso: (i) => Offset(0.8 - i * 0.08, 0.5));
      expect(esquerda.nomes, ['proximaPagina']);

      // 0,2 → 0,6 em ~2 s = 0,2 larguras/s
      final lento = Simulador()
        ..frames(
          HandPose.aberta,
          60,
          pulso: (i) => Offset(0.2 + i * 0.0066, 0.5),
        );
      expect(lento.nomes, isEmpty);
    });

    test('deslize continua valendo com frames de "outro" no meio', () {
      final s = Simulador()
        ..frames(HandPose.aberta, 3, pulso: (_) => const Offset(0.2, 0.5))
        ..frames(HandPose.aberta, 1, pulso: (_) => const Offset(0.25, 0.5))
        ..frames(HandPose.outro, 2, pulso: (i) => Offset(0.31 + i * 0.06, 0.5))
        ..frames(null, 1)
        ..frames(HandPose.aberta, 3, pulso: (_) => const Offset(0.5, 0.5));
      expect(s.nomes, ['paginaAnterior']);
    });

    test('nenhum comando no intervalo de 400 ms após outro', () {
      final s = Simulador()
        ..frames(HandPose.apontar, 3)
        ..frames(HandPose.pinca, 3)
        ..frames(HandPose.apontar, 1); // clica
      expect(s.nomes, ['clicar']);
      s
        ..frames(HandPose.pinca, 3)
        ..frames(HandPose.apontar, 1); // ~130 ms depois: ignorado
      expect(s.nomes, ['clicar']);
      s
        ..frames(HandPose.apontar, 12) // passa dos 400 ms
        ..frames(HandPose.pinca, 3)
        ..frames(HandPose.apontar, 1);
      expect(s.nomes, ['clicar', 'clicar']);
    });

    test('sumir a mão durante o arrasto encerra o arrasto', () {
      final s = Simulador()
        ..frames(HandPose.apontar, 3)
        ..frames(HandPose.pinca, 35)
        ..frames(null, 3);
      expect(s.nomes, ['inicioArrasto', 'fimArrasto']);
      expect(s.maquina.estado, EstadoGesto.ocioso);
    });
  });

  group('suavização da pose', () {
    test('frames com confiança abaixo do limiar são ignorados', () {
      final p = PoseSmoother();
      for (var i = 0; i < 3; i++) {
        p.adicionar(resultado(HandPose.apontar));
      }
      for (var i = 0; i < 10; i++) {
        p.adicionar(resultado(HandPose.punho, 0.5));
      }
      expect(p.estavel, HandPose.apontar);
    });

    test('um frame isolado de outra pose não muda o estado', () {
      final p = PoseSmoother();
      for (var i = 0; i < 3; i++) {
        p.adicionar(resultado(HandPose.apontar));
      }
      p.adicionar(resultado(HandPose.punho));
      p.adicionar(null); // uma falha do detector também não
      p.adicionar(resultado(HandPose.apontar));
      expect(p.estavel, HandPose.apontar);
    });

    test('apontar e pinça valem com 2 frames; as outras poses com 3', () {
      final p = PoseSmoother();
      p.adicionar(resultado(HandPose.apontar));
      expect(p.estavel, isNull);
      p.adicionar(resultado(HandPose.apontar));
      expect(p.estavel, HandPose.apontar);
      p.adicionar(resultado(HandPose.pinca));
      p.adicionar(resultado(HandPose.pinca));
      expect(p.estavel, HandPose.pinca);
      p.adicionar(resultado(HandPose.punho));
      p.adicionar(resultado(HandPose.punho));
      expect(p.estavel, HandPose.pinca);
      p.adicionar(resultado(HandPose.punho));
      expect(p.estavel, HandPose.punho);
    });

    test('a pose muda depois de 3 frames seguidos', () {
      final p = PoseSmoother();
      p.adicionar(resultado(HandPose.aberta));
      p.adicionar(resultado(HandPose.aberta));
      expect(p.estavel, isNull);
      p.adicionar(resultado(HandPose.aberta));
      expect(p.estavel, HandPose.aberta);
    });
  });

  group('cursor', () {
    test('cover: centro vai ao centro e o que foi cortado fica na borda', () {
      // Imagem 3:4 numa tela 9:20: a imagem é ampliada pela altura e as
      // laterais são cortadas.
      const imagem = Size(240, 320);
      const tela = Size(360, 800);
      expect(
        coverParaTela(const Offset(0.5, 0.5), imagem, tela),
        const Offset(180, 400),
      );
      expect(coverParaTela(const Offset(0.5, 0), imagem, tela).dy, 0);
      expect(coverParaTela(const Offset(0.5, 1), imagem, tela).dy, 800);
      // Largura ampliada = 240 × 2,5 = 600; cortam-se 120 px de cada lado.
      expect(coverParaTela(const Offset(0.6, 0.5), imagem, tela).dx, 240);
      expect(coverParaTela(const Offset(0.05, 0.5), imagem, tela).dx, 0);
      expect(coverParaTela(const Offset(0.95, 0.5), imagem, tela).dx, 360);
    });

    test('One Euro: parado tira o tremor, em movimento quase não atrasa', () {
      final parado = FiltroUmEuro();
      var t = Duration.zero;
      var desvioMax = 0.0;
      for (var i = 0; i < 40; i++) {
        final ruido = i.isEven ? 0.01 : -0.01; // tremor de ±1%
        final y = parado.filtrar(0.5 + ruido, t);
        if (i > 5) desvioMax = math.max(desvioMax, (y - 0.5).abs());
        t += passo;
      }
      expect(desvioMax, lessThan(0.005));

      final movendo = FiltroUmEuro();
      t = Duration.zero;
      var y = 0.0;
      for (var i = 0; i < 15; i++) {
        y = movendo.filtrar(i * 0.04, t); // ~1,2 larguras/s
        t += passo;
      }
      expect(y, closeTo(14 * 0.04, 0.03)); // atraso de menos de 1 frame
    });

    test('congelado no início da pinça', () {
      final c = CursorMapper();
      final inicio = c.atualizar(const Offset(0.5, 0.5), Duration.zero);
      c.congelar(Duration.zero);
      expect(
        c.atualizar(const Offset(0.8, 0.8), const Duration(milliseconds: 100)),
        inicio,
      );
      expect(
        c.atualizar(const Offset(0.8, 0.8), const Duration(milliseconds: 200)),
        isNot(inicio),
      );
    });
  });

  group('GestureViewModel', () {
    test('liga pose, cursor e comandos', () async {
      var agora = Duration.zero;
      final rastreamento = HandTrackingViewModel();
      final vm = GestureViewModel(rastreamento, agora: () => agora);
      final recebidos = <String>[];
      final sub = vm.comandos.listen((c) => recebidos.add(c.nome));

      // Indicador em x = 0,3 da imagem.
      HandFrame quadro(HandPose pose) => HandFrame(
        pontos: [
          for (var i = 0; i < 21; i++)
            i == 8 ? const Offset(30, 50) : const Offset(50, 80),
        ],
        tamanhoImagem: const Size(100, 100),
        score: 1,
        pose: resultado(pose),
      );
      void enviar(HandPose pose, int n) {
        for (var i = 0; i < n; i++) {
          vm.processar(quadro(pose));
          agora += passo;
        }
      }

      enviar(HandPose.apontar, 4);
      expect(vm.poseEstavel, HandPose.apontar);
      expect(vm.cursor!.dx, closeTo(0.3, 1e-9));
      enviar(HandPose.pinca, 5);
      enviar(HandPose.apontar, 4);
      await Future<void>.delayed(Duration.zero);
      expect(recebidos, ['clicar']);
      expect(vm.log.single.$2, isA<Clicar>());

      await sub.cancel();
      vm.dispose();
      rastreamento.dispose();
    });
  });
}
