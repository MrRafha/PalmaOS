import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:palmaos/models/hand_pose.dart';
import 'package:palmaos/services/pose_classifier.dart';

/// Testes do classificador com o modelo que vai no app
/// (`assets/model/model.tflite`).
///
/// Se o runtime nativo do LiteRT não carregar no `flutter test` deste PC, os
/// testes que dependem do modelo são pulados (o plano prevê teste no
/// aparelho como alternativa). Os de lógica pura rodam sempre.
void main() {
  PoseClassifier? classificador;
  String? motivoPulo;

  setUpAll(() {
    try {
      classificador = PoseClassifier.deBytes(
        File('assets/model/model.tflite').readAsBytesSync(),
      );
    } catch (e) {
      motivoPulo = 'LiteRT não carregou no flutter test: $e';
      // ignore: avoid_print
      print(motivoPulo);
    }
  });

  tearDownAll(() => classificador?.fechar());

  test('labels.txt do app está na ordem de HandPose', () {
    final labels = File(
      'assets/model/labels.txt',
    ).readAsLinesSync().map((l) => l.trim()).where((l) => l.isNotEmpty);
    expect(
      () => PoseClassifier.conferirLabels(labels.toList()),
      returnsNormally,
    );
    expect(
      () => PoseClassifier.conferirLabels(['punho', 'aberta']),
      throwsStateError,
    );
  });

  test('ResultadoPose escolhe a maior probabilidade e aplica o limiar', () {
    const r = ResultadoPose(probabilidades: [0.05, 0.1, 0.75, 0.05, 0.05]);
    expect(r.pose, HandPose.apontar);
    expect(r.confianca, 0.75);
    expect(r.confiavel, isTrue);
    const incerto = ResultadoPose(probabilidades: [0.3, 0.2, 0.2, 0.2, 0.1]);
    expect(incerto.confiavel, isFalse);
  });

  test('devolve 5 probabilidades que somam 1', () {
    if (classificador == null) return markTestSkipped(motivoPulo!);
    final r = classificador!.classificar(List.filled(42, 0.1));
    expect(r.probabilidades.length, 5);
    expect(r.probabilidades.reduce((a, b) => a + b), closeTo(1, 1e-4));
  });

  // Vetores exportados pelo notebook para ESTE modelo (copiar a cada
  // retreino de trained_model/test_vectors.json).
  final vetores = File('test/fixtures/model_vectors.json');
  test(
    'bate com as probabilidades do Python (model_vectors.json)',
    () {
      if (classificador == null) return markTestSkipped(motivoPulo!);
      final casos = (jsonDecode(vetores.readAsStringSync()) as List)
          .cast<Map<String, dynamic>>();
      expect(casos, isNotEmpty);
      for (final caso in casos) {
        final features = [
          for (final v in caso['features'] as List) (v as num).toDouble(),
        ];
        final esperado = [
          for (final v in caso['probabilidades'] as List) (v as num).toDouble(),
        ];
        final r = classificador!.classificar(features);
        for (var i = 0; i < 5; i++) {
          expect(
            r.probabilidades[i],
            closeTo(esperado[i], 1e-3),
            reason: '${caso['classe']}, classe $i',
          );
        }
      }
    },
    skip: vetores.existsSync()
        ? false
        : 'sem test/fixtures/model_vectors.json (gerar retreinando no Colab)',
  );

  test('acerta quase todo o dataset em que foi treinado', () {
    if (classificador == null) return markTestSkipped(motivoPulo!);
    final linhas = File('../dataset/features.csv').readAsLinesSync();
    var acertos = 0, total = 0;
    for (final linha in linhas.skip(1)) {
      final campos = linha.split(',');
      if (campos.length != 45) continue;
      final real = HandPose.porId(campos[1]);
      if (real == null) continue;
      final r = classificador!.classificar([
        for (final v in campos.skip(3)) double.parse(v),
      ]);
      total++;
      if (r.pose == real) acertos++;
    }
    // Treino 3: 802 amostras de uma pessoa (dataset novo de 11/12/2026).
    expect(total, greaterThan(500));
    // Treino + validação + teste juntos (no Treino 3: 797 de 802).
    expect(acertos / total, greaterThan(0.9), reason: '$acertos de $total');
  });
}
