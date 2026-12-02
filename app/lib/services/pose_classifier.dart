import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_litert/flutter_litert.dart' show Interpreter;

import '../config/gesture_config.dart';
import '../models/hand_pose.dart';
import 'feature_extractor.dart';

/// Resultado do classificador para um frame.
class ResultadoPose {
  const ResultadoPose({required this.probabilidades});

  /// Probabilidades na ordem de [HandPose.values] (= `labels.txt`).
  final List<double> probabilidades;

  int get _indice {
    var melhor = 0;
    for (var i = 1; i < probabilidades.length; i++) {
      if (probabilidades[i] > probabilidades[melhor]) melhor = i;
    }
    return melhor;
  }

  HandPose get pose => HandPose.values[_indice];
  double get confianca => probabilidades[_indice];

  /// `true` se a confiança passa do limiar de [GestureConfig].
  bool get confiavel => confianca >= GestureConfig.limiarConfianca;
}

/// Classificador de pose da mão: 42 features → 5 probabilidades.
///
/// Roda o `model.tflite` treinado no notebook. A normalização estatística
/// está dentro do modelo; a entrada são as features do [FeatureExtractor].
/// O modelo é minúsculo (~58 KB) e roda em menos de 1 ms, então pode ficar
/// na thread principal.
class PoseClassifier {
  PoseClassifier._(this._interpreter);

  static const String assetModelo = 'assets/model/model.tflite';
  static const String assetLabels = 'assets/model/labels.txt';

  final Interpreter _interpreter;
  bool _fechado = false;

  /// Carrega o modelo dos assets e confere se o `labels.txt` está na mesma
  /// ordem de [HandPose].
  static Future<PoseClassifier> carregar() async {
    final labels = (await rootBundle.loadString(assetLabels))
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    conferirLabels(labels);
    return PoseClassifier._(await Interpreter.fromAsset(assetModelo));
  }

  /// Cria a partir dos bytes do `.tflite` (usado nos testes).
  factory PoseClassifier.deBytes(Uint8List modelo) =>
      PoseClassifier._(Interpreter.fromBuffer(modelo));

  /// Lança [StateError] se a ordem das classes do modelo não for a de
  /// [HandPose].
  static void conferirLabels(List<String> labels) {
    final esperado = HandPose.values.map((p) => p.id).toList();
    if (labels.length != esperado.length ||
        !Iterable<int>.generate(
          labels.length,
        ).every((i) => labels[i] == esperado[i])) {
      throw StateError(
        'labels.txt do modelo ($labels) não bate com HandPose ($esperado)',
      );
    }
  }

  ResultadoPose classificar(List<double> features) {
    if (_fechado) throw StateError('PoseClassifier já foi fechado');
    if (features.length != FeatureExtractor.numFeatures) {
      throw ArgumentError.value(features.length, 'features');
    }
    final entrada = [Float32List.fromList(features)];
    final saida = [List<double>.filled(HandPose.values.length, 0)];
    _interpreter.run(entrada, saida);
    return ResultadoPose(probabilidades: List.unmodifiable(saida[0]));
  }

  void fechar() {
    if (_fechado) return;
    _fechado = true;
    _interpreter.close();
  }
}
