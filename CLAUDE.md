# PalmaOS

Shell para Android controlado por gestos da mão (câmera + ML), com modo óculos para VR Box. Trabalho final de Dispositivos Móveis (IFPI).

## Onde está cada coisa

- `docs/plano-de-implementacao.md`: **roteiro de execução por etapas, com caixas de seleção. Comece por aqui e trabalhe uma etapa por vez.**
- `docs/gestos.md`: classes do modelo, comandos e máquina de estados
- `docs/arquitetura.md`: camadas MVVM, fluxo por frame, consistência Python × Flutter
- `docs/plano-camera-30fps.md`: plano da câmera nativa e da meta de 30 fps (Etapa 8b)
- `docs/modo-oculos.md`, `docs/riscos.md`, `docs/cronograma.md`
- `notebook/PalmaOS_Training.ipynb`: treino no Colab (não editar o JSON do notebook à mão)
- `app/`: projeto Flutter
- `trained_model/`: artefatos do modelo (`model.tflite`, `labels.txt`, `feature_spec.json`, `test_vectors.json`)

## Regras do projeto

- Flutter + Dart, só Android, minSdk 24. MVVM + Provider: views falam só com viewmodels.
- Pontos da mão com `hand_detection` (coordenadas em pixels). Classificador próprio com `flutter_litert`.
- O `FeatureExtractor` em Dart deve reproduzir **exatamente** `features_from_points` do notebook; o teste com `test/fixtures/test_vectors.json` precisa passar.
- Ordem das classes (igual ao `labels.txt`): `aberta, punho, apontar, pinca, outro`.
- Tempos e limiares de gestos só em `lib/config/gesture_config.dart`.
- Lógica que não depende de câmera é Dart puro e coberta por `flutter test`.
- Nunca versionar fotos de pessoas.
- Textos da interface, comentários e commits em português.
- Ao concluir uma etapa, marcar as caixas em `docs/plano-de-implementacao.md`.
