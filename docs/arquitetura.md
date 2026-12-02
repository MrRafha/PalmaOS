# Arquitetura

## Stack

| Parte | Tecnologia |
|---|---|
| App | Flutter / Dart, **Android** |
| Organização | MVVM + Provider (padrão da disciplina) |
| Pontos da mão | MediaPipe Hand Landmarker |
| Classificador | Modelo próprio `.tflite`, rodando com `flutter_litert` |
| Treino | Python, TensorFlow/Keras, Google Colab |

## Pacotes candidatos

A comparação completa e o plano B estão em [plano de implementação](plano-de-implementacao.md#decisão-pacote-de-pontos-da-mão).

| Necessidade | Pacote | Observação |
|---|---|---|
| Câmera e stream de frames | `camera` | |
| Pontos da mão | **`hand_detection`** | Funciona com stream da câmera e com foto da galeria, coordenadas em pixels. Plano B para o ao vivo: `hand_landmarker` (MediaPipe nativo, só stream) |
| Classificador próprio | `flutter_litert` | Usado no capítulo da disciplina |
| Galeria | `photo_manager` (app Galeria) e `image_picker` (Laboratório) | |
| Estado | `provider` | |
| Arquivos | `path_provider` | Salvar o `features.csv` da coleta |

## Camadas (MVVM)

```text
lib/
├── main.dart
├── models/
│   ├── hand_pose.dart            # enum: aberta, punho, apontar, pinca, outro
│   ├── hand_frame.dart           # pontos + pose + confiança de um frame
│   └── gesture_command.dart      # clicar, arrastar, voltar, inicio, trocarPagina
├── services/
│   ├── camera_service.dart       # câmera frontal/traseira, stream de frames
│   ├── hand_landmark_service.dart# frame -> 21 pontos
│   ├── feature_extractor.dart    # 21 pontos -> 42 features (igual ao notebook)
│   ├── pose_classifier.dart      # 42 features -> pose (TFLite)
│   └── dataset_recorder.dart     # grava features.csv no modo coleta
├── viewmodels/
│   ├── hand_tracking_viewmodel.dart  # pipeline por frame + suavização
│   ├── gesture_viewmodel.dart        # máquina de estados -> comandos
│   ├── shell_viewmodel.dart          # telas abertas, foco, modo óculos/suporte
│   └── lab_viewmodel.dart            # classificar foto da câmera/galeria
└── views/
    ├── shell/                    # tela inicial, cursor, moldura dos apps
    ├── stereo_view.dart          # duplica qualquer tela lado a lado (modo óculos)
    ├── apps/galeria, apps/camera, apps/laboratorio, apps/coleta
    └── widgets/                  # botões grandes com hover, cursor
```

## Fluxo por frame

```text
CameraService (stream)
   │  ~10–15 fps, descarta frames enquanto o anterior é processado
   ▼
HandLandmarkService ──► 21 pontos (ou nenhuma mão)
   ▼
FeatureExtractor ──► 42 features
   ▼
PoseClassifier ──► pose + confiança
   ▼
HandTrackingViewModel ──► suavização (3 frames) + posição do cursor (EMA)
   ▼
GestureViewModel ──► comando (clicar, voltar, ...)
   ▼
ShellViewModel ──► atualiza a interface
```

## Consistência entre Python e Flutter

É o ponto que mais quebra projetos de ML embarcado. O `FeatureExtractor` em Dart precisa reproduzir **exatamente** a função `features_from_points` do notebook:

1. subtrair o ponto 0 (pulso);
2. dividir pela distância entre os pontos 0 e 9;
3. girar para que o vetor 0 → 9 aponte para cima;
4. achatar em `[x0, y0, x1, y1, ...]`.

A normalização estatística (média/desvio) já está **dentro do `.tflite`**, então o app não precisa dela. A especificação fica em `trained_model/feature_spec.json`.

**Teste de consistência:** o notebook exporta algumas amostras com as probabilidades esperadas, e um teste unitário em Dart confere se o app chega ao mesmo resultado.

## Desempenho

- Inferência limitada a cerca de 10 a 15 fps. Para a interface, é suficiente.
- Processar em resolução baixa (por exemplo, 640×480).
- O classificador próprio é minúsculo (dezenas de KB). O custo está na detecção dos pontos da mão.
