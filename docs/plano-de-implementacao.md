# Plano de implementação

Roteiro passo a passo para construir o PalmaOS. Cada etapa tem objetivo, tarefas, arquivos e um **critério de pronto**. Não comece uma etapa sem o critério da anterior cumprido.

> Para quem executa com o Claude Code: trabalhe **uma etapa por sessão**, marque as caixas deste arquivo ao concluir e faça commit no fim de cada etapa. O contexto geral do projeto está em [`CLAUDE.md`](../CLAUDE.md).

## Visão rápida

| # | Etapa | Período | Depende de |
|---|---|---|---|
| 0 | Ambiente e projeto Flutter | 02–03/12 | — |
| 1 | Protótipo: câmera + pontos da mão | 03–05/12 | 0 |
| 2 | `FeatureExtractor` + teste de consistência | 05–06/12 | 1 |
| 3 | Modo de coleta → `features.csv` | 06–08/12 | 2 |
| 4 | Coleta do dataset + treino no Colab | 08–11/12 | 3 |
| 5 | `PoseClassifier` + Laboratório (câmera e galeria) | 11–14/12 | 4 |
| 6 | Motor de gestos (suavização, cursor, máquina de estados) | 14–17/12 | 5 |
| 7 | Shell: tela inicial, cursor, apps internos | 17–21/12 | 6 |
| 8 | Modo óculos | 22–28/12 | 7 |
| 9 | Testes com usuários, relatório e vídeo | 29/12–11/01 | 8 |

O ponto de corte, se atrasar: até a etapa 7 o checklist da disciplina está completo. A etapa 8 é o diferencial.

---

## Decisão: pacote de pontos da mão

Pesquisa feita em 01/12/2026 nos dois candidatos:

| | `hand_detection` 4.3.2 | `hand_landmarker` 3.1.0 |
|---|---|---|
| Como funciona | Modelos do MediaPipe rodando via TFLite (`flutter_litert`) num isolate | MediaPipe nativo do Android via JNI |
| Foto da galeria (bytes) | ✅ `detect(bytes)` | ❌ só stream da câmera (`processFrame`). O `detect()` síncrono foi removido na 3.0.0 |
| Stream da câmera | ✅ `detectFromCameraImage(image, rotation:, maxDim:)` | ✅ `processFrame` + `landmarkStream` |
| Coordenadas | **Pixels** da imagem original | Normalizadas 0–1, no referencial do sensor (sem rotação) |
| Plataformas | Android, iOS, desktop, web | Só Android |
| Requisitos | Flutter ≥ 3.47.5, Dart ≥ 3.10, minSdk 24. Depende de `opencv_dart` (APK maior) | Flutter ≥ 3.44, JDK 17, minSdk 24 |
| GPU no Android | Não (CPU/XNNPACK); `useCompiledModel: true` tenta GPU/NPU | Sim |

**Escolha: `hand_detection`.** Ele resolve câmera **e** galeria com o mesmo modelo, então as features do Laboratório e do uso ao vivo saem do mesmo detector. Além disso, as coordenadas já vêm em pixels, como o notebook espera.

**Plano B:** se o desempenho ao vivo ficar abaixo de ~10 fps no aparelho, testar `useCompiledModel: true`. Se ainda assim não der, usar `hand_landmarker` no stream ao vivo e `hand_detection` só no Laboratório. Nesse caso o dataset precisa ser coletado com o detector do stream (ver etapa 3).

**Consequência importante para o treino:** o detector do app não é idêntico ao MediaPipe do Python. Por isso o dataset principal deve ser coletado **pelo próprio app** (modo de coleta → `features.csv`, `MODO = "csv"` no notebook). Assim, treino e uso ao vivo usam exatamente o mesmo detector. O modo `imagens` do notebook fica como alternativa.

---

## Etapa 0 — Ambiente e projeto Flutter

**Objetivo:** projeto Flutter rodando no celular com as dependências instaladas.

- [x] Flutter ≥ 3.47.5 (`flutter --version`), JDK 17, Android Studio ou só o SDK com `adb`
- [x] Celular Android em modo desenvolvedor, depuração USB ativa
- [x] Criar o projeto dentro de `app/`:
  ```bash
  cd app
  flutter create --org io.github.mrrafha --project-name palmaos --platforms android .
  ```
- [x] Em `android/app/build.gradle(.kts)`: `minSdk = 24`
- [x] Em `AndroidManifest.xml`: permissão `android.permission.CAMERA`, e `READ_MEDIA_IMAGES` (e `READ_EXTERNAL_STORAGE` com `maxSdkVersion="32"`) para a galeria
- [x] Dependências no `pubspec.yaml`:
  ```yaml
  dependencies:
    camera: ^0.12.1
    hand_detection: ^4.3.2
    flutter_litert: ^4.2.0
    provider: ^6.1.0
    image_picker: ^1.1.0
    photo_manager: ^3.5.0
    path_provider: ^2.1.0
    share_plus: ^10.0.0      # exportar o features.csv
    permission_handler: ^11.3.0
  ```
  As versões acima são pontos de partida: rodar `flutter pub outdated` e aceitar as versões compatíveis.
- [x] Estrutura de pastas vazia de `lib/` conforme [arquitetura](arquitetura.md)
- [x] `analysis_options.yaml` com `flutter_lints`

**Pronto quando:** `flutter run` abre um app vazio no celular.

---

## Etapa 1 — Protótipo: câmera + pontos da mão

**Objetivo:** ver os 21 pontos desenhados sobre a câmera em tempo real, nas duas câmeras, e medir o fps.

Arquivos:
- `lib/services/camera_service.dart`: inicializa `CameraController` (`ResolutionPreset.low`: o `medium` dava só 7 fps no M32, ver [notas técnicas](notas-tecnicas.md); `enableAudio: false`), troca frontal/traseira, expõe o stream de `CameraImage`
- `lib/services/hand_landmark_service.dart`: cria o `HandDetector` (`HandDetector.create(...)`, `maxDetections: 1`), recebe frames, chama `detectFromCameraImage(image, rotation: ..., maxDim: 640)`, descarta frames enquanto um está sendo processado (`FrameThrottle` do pacote ou uma flag `_ocupado`), emite `List<Offset>` com os 21 pontos em pixels + tamanho da imagem usada
- `lib/viewmodels/hand_tracking_viewmodel.dart` (`ChangeNotifier`): estado atual (pontos, sem mão, fps)
- `lib/views/debug/landmarks_debug_view.dart`: `CameraPreview` + `CustomPaint` com pontos e conexões, fps no canto, botão de trocar câmera

Tarefas:
- [x] Descobrir o valor certo de `rotation` (`CameraFrameRotation`) a partir de `sensorOrientation` para frontal e traseira, de modo que os pontos fiquem **em pé** (pulso embaixo quando a mão está levantada)
- [x] Desenhar os pontos alinhados com o preview nas duas câmeras (a frontal é espelhada no preview)
- [x] Mostrar fps de detecção
- [x] Anotar em `docs/notas-tecnicas.md`: rotação usada por câmera, se a frontal precisa de espelhamento no desenho, tamanho da imagem que chega ao detector, fps medido no aparelho

**Pronto quando:** os pontos acompanham a mão nas duas câmeras, alinhados com o preview, com **≥ 10 fps**. Se não chegar a 10 fps, aplicar o plano B antes de seguir.

---

## Etapa 2 — `FeatureExtractor` + teste de consistência

**Objetivo:** o app calcula as 42 features **exatamente** como o notebook.

Arquivos:
- `lib/services/feature_extractor.dart`: função pura `List<double> extract(List<Offset> pontos)` com os 4 passos (ver [arquitetura](arquitetura.md#consistência-entre-python-e-flutter)):
  1. subtrai o ponto 0;
  2. divide por `|p9 - p0|` (+1e-6);
  3. `ang = atan2(ref.x, -ref.y)`, `c = cos(ang)`, `s = sin(ang)`, e cada ponto vira `(c·x + s·y, -s·x + c·y)`;
  4. achata em `[x0, y0, x1, y1, ...]`.
- `test/feature_extractor_test.dart`
- `test/fixtures/test_vectors.json`

Tarefas:
- [x] Rodar o notebook em `MODO = "demo"` no Colab e copiar `trained_model/test_vectors.json` para `app/test/fixtures/`
- [x] Teste: para cada caso, `extract(pontos_px)` bate com `features` com tolerância `1e-4`
- [x] Teste: pontos girados, transladados e escalados geram as mesmas features (invariância)

**Pronto quando:** `flutter test` passa. Isso roda sem celular, então dá para fazer no PC.

---

## Etapa 3 — Modo de coleta → `features.csv`

**Objetivo:** gerar o dataset pelo próprio app, com o mesmo detector do uso ao vivo.

Arquivos:
- `lib/services/dataset_recorder.dart`: abre/cria `features.csv` no diretório do app (`path_provider`), escreve o cabeçalho `pessoa,classe,camera,x0,y0,...,x20,y20` e adiciona linhas
- `lib/viewmodels/collection_viewmodel.dart`: pessoa atual, classe atual, câmera, contador por classe, estado gravando/parado
- `lib/views/apps/coleta_view.dart`: preview com os pontos, campo do nome da pessoa, seletor de classe, botão gravar, contadores, botão exportar (`share_plus`)

Regras:
- [x] Contagem regressiva de 3 s antes de gravar (tempo de posicionar a mão)
- [x] Grava no máximo **5 amostras por segundo** (frames seguidos são quase iguais)
- [x] Só grava frames **com mão detectada**
- [x] Grava por 10 s e para sozinho
- [x] Contador por classe e por câmera na tela
- [x] Botão "desfazer última gravação" (apaga as linhas da última sessão)
- [x] Coluna `camera` = `frontal` ou `traseira`

**Pronto quando:** dá para gravar as 5 classes, exportar o CSV e ele abre no notebook com `MODO = "csv"` sem erro.

---

## Etapa 4 — Coleta do dataset + treino

**Objetivo:** primeiro modelo real.

- [ ] Coletar no **modo suporte (câmera frontal)**: pelo menos 3 pessoas, as 5 classes, ~150+ amostras por classe no total. Seguir as dicas de [`dataset/README.md`](../dataset/README.md), principalmente o `outro` (transições) e a pinça quase fechada
  - 02/12: só 1 pessoa por enquanto (1116 amostras). Treino 1 feito assim; retreinar quando houver mais pessoas. Ver [resultados](resultados.md)
- [x] Juntar os CSVs de cada aparelho/pessoa num só `features.csv`
- [x] Colab: `MODO = "csv"`, executar tudo
- [x] Registrar em `docs/resultados.md`: acurácia e F1 por modelo (Regressão Logística, Random Forest, MLP), matriz de confusão, limiar escolhido
- [x] Copiar `model.tflite`, `labels.txt` e `feature_spec.json` para `trained_model/` e `app/assets/model/`
- [x] O `features.csv` pode ir para o repositório (só números); fotos, nunca

**Pronto quando:** F1 macro no teste (pessoas nunca vistas) **≥ 0,85**. Se ficar abaixo, coletar mais dados das classes que mais confundem antes de seguir.

---

## Etapa 5 — `PoseClassifier` + Laboratório

**Objetivo:** inferência offline no app e o requisito de câmera e galeria cumprido.

Arquivos:
- `lib/models/hand_pose.dart`: `enum HandPose { aberta, punho, apontar, pinca, outro }` (mesma ordem do `labels.txt`)
- `lib/services/pose_classifier.dart`: `Interpreter.fromAsset('assets/model/model.tflite')`, entrada `[[42 floats]]`, saída `[1, 5]`, devolve `(HandPose, confiança, probabilidades)`; `close()` no dispose
- `lib/viewmodels/lab_viewmodel.dart` e `lib/views/apps/laboratorio_view.dart`: tirar foto (`image_picker`, câmera) ou escolher da galeria → `HandDetector.detect(bytes)` → features → classificador → imagem com os pontos e barras de probabilidade
- `pubspec.yaml`: declarar `assets/model/`

Tarefas:
- [x] Teste unitário: com o modelo do demo, as `features` do `test_vectors.json` geram as `probabilidades` esperadas (tolerância `1e-3`). Se o `flutter_litert` não rodar em `flutter test`, fazer como teste de integração no aparelho
  - 02/12: o LiteRT roda no `flutter test` do Windows. Como o modelo demo foi substituído, o teste confere o modelo atual contra o `dataset/features.csv` (> 90% de acerto); o teste exato com `model_vectors.json` passa a valer no próximo retreino (o notebook agora exporta vetores também no modo `csv`)
- [x] Mostrar pose + confiança ao vivo na tela de debug da etapa 1
- [x] Laboratório funcionando com câmera e galeria

**Pronto quando:** a pose ao vivo aparece na tela de debug e o Laboratório classifica fotos da câmera e da galeria.

---

## Etapa 6 — Motor de gestos

**Objetivo:** transformar a pose de cada frame em **comandos** e posição de cursor. Esta etapa é Dart puro e **toda testável sem celular**, com frames simulados.

Arquivos:
- `lib/models/hand_frame.dart`: `timestamp`, `pontos` (ou null), `pose`, `confiança`
- `lib/models/gesture_command.dart`: `clicar`, `inicioArrasto`, `arrastar(delta)`, `fimArrasto`, `paginaAnterior`, `proximaPagina`, `voltar`, `inicio`
- `lib/services/pose_smoother.dart`: limiar de confiança + pose estável por N frames
- `lib/services/cursor_mapper.dart`: ponta do indicador (ponto 8) → posição na tela (área ativa central de 60%, EMA, congelamento no início da pinça)
- `lib/services/gesture_state_machine.dart`: máquina de estados de [`gestos.md`](gestos.md)
- `lib/viewmodels/gesture_viewmodel.dart`: liga tudo e expõe `cursor` (Offset?) e um stream de `GestureCommand`
- `lib/config/gesture_config.dart`: **todos** os tempos e limiares num lugar só

Valores iniciais (`gesture_config.dart`):

| Parâmetro | Valor |
|---|---|
| Limiar de confiança | o escolhido no notebook (0,7 se não houver) |
| Frames para estabilizar a pose | 3 |
| Clique: pinça máxima | 600 ms (800 ms desde 02/12) |
| Mão aberta parada → voltar | 1000 ms |
| Punho → início | 1500 ms |
| Deslize: velocidade mínima do pulso | 1,2 larguras de tela/s |
| Intervalo após comando | 400 ms |
| Área ativa do cursor | 60% central |
| EMA do cursor (α) | 0,35 |
| Congelar cursor no início da pinça | 150 ms |

Testes (`test/gesture_state_machine_test.dart` etc.), um por regra:
- [x] apontar → pinça curta → apontar gera **um** `clicar`
- [x] pinça longa gera `inicioArrasto`, `arrastar`, `fimArrasto`
- [x] mão aberta parada 1 s gera `voltar`, e só uma vez
- [x] punho 1,5 s gera `inicio`; punho 1 s não gera nada
- [x] deslize rápido para a esquerda gera `proximaPagina` (convenção do toque); movimento lento não
- [x] frames com confiança abaixo do limiar são ignorados
- [x] um frame isolado de outra pose (ruído) não muda o estado
- [x] nenhum comando no intervalo de 400 ms após outro
- [x] cursor: canto da área ativa vira canto da tela; fora dela, fica preso na borda

- 02/12: testado no M32. Clique, arrasto, voltar e início funcionam na frontal. Ajustes: clique máximo 600 → 800 ms e tolerância a `outro` ao abrir a pinça; deslize segue a convenção do toque (mão para a esquerda = próxima página). Limitação: o modelo ainda confunde apontar com pinça, e a pinça na câmera traseira é ruim — mais dados de pinça (traseira) no próximo retreino. O `timestamp` ficou no `GestureViewModel` (relógio injetável) em vez de no `HandFrame`.

**Pronto quando:** todos os testes passam e, na tela de debug, o cursor segue o dedo e os comandos aparecem num log na tela.

---

## Etapa 7 — Shell: tela inicial, cursor e apps internos

**Objetivo:** o PalmaOS usável no modo suporte.

Arquivos:
- `lib/viewmodels/shell_viewmodel.dart`: pilha de telas abertas, página atual da home, modo (`suporte`/`oculos`)
- `lib/views/shell/shell_view.dart`: moldura com o app atual + camada do cursor por cima
- `lib/views/shell/home_view.dart`: grade paginada de apps internos (ícones grandes, ≥ 64 dp)
- `lib/views/widgets/hover_target.dart`: widget que registra a própria área na tela. O shell testa a posição do cursor contra essas áreas para destacar (hover) e receber o `clicar`
- `lib/views/widgets/cursor_overlay.dart`: desenha o cursor e um anel de progresso nos gestos de segurar (voltar/início)
- `lib/views/apps/galeria_view.dart`: grade de fotos (`photo_manager`), abrir foto, deslizar troca de foto
- `lib/views/apps/camera_view.dart`: preview e pinça para tirar foto (salva na galeria)
- Laboratório e Coleta (etapas 3 e 5) viram apps da home

Comportamento:
- [x] `clicar` aciona o `HoverTarget` sob o cursor
- [x] `voltar` fecha o app atual; na home, não faz nada
- [x] `inicio` volta para a home de qualquer lugar
- [x] `proximaPagina`/`paginaAnterior` trocam a página da home ou a foto na galeria
- [x] `arrastar` rola listas
- [x] Toque na tela continua funcionando (essencial para depurar)
- [x] Feedback visual de cada comando (animação curta) para o vídeo ficar claro

**Atenção à câmera:** o app Câmera e o motor de gestos usam a mesma câmera. O `CameraService` é único e compartilhado; o app Câmera tira foto com `takePicture()` sem parar o stream (testar no aparelho; se conflitar, pausar o stream durante a foto).

- 02/12 (decisão): o foco passa a ser a **câmera traseira** (modo óculos). A traseira é a câmera padrão do app; a frontal fica só para depurar. Próximos passos: nova coleta de gestos na traseira e retreino, depois o modo óculos e, se der tempo, um ambiente 3D interativo; otimização no fim. Testado: abrir Galeria e Câmera, tirar foto e voltar funcionam por gestos; permissão da galeria (faltava `READ_MEDIA_VIDEO`) e deslize da home corrigidos, a confirmar.
- 02/12: cursor sobre o dedo. Saíram a área ativa de 60% e a EMA; agora a imagem é mapeada com o mesmo corte (cover) da câmera em tela cheia, que vira fundo da home (passthrough), e a suavização é o filtro One Euro. Coleta e Pontos da mão ignoram os comandos de gesto (sai pelo botão voltar do Android), para a mão aberta não fechar o app durante a coleta.

**Pronto quando:** dá para, sem tocar na tela, abrir a Galeria, passar fotos, voltar, abrir a Câmera, tirar uma foto e voltar ao início.

---

## Etapa 8 — Modo óculos

**Objetivo:** o mesmo shell dentro do VR Box. Detalhes em [`modo-oculos.md`](modo-oculos.md).

- [ ] **Primeiro de tudo:** confirmar que a câmera traseira enxerga com o celular dentro do VR Box (tampa removível ou recorte). Tirar foto de teste
- [x] `lib/views/shell/stereo_view.dart`: tela em paisagem dividida ao meio, com o shell desenhado nas duas metades (duas instâncias do mesmo widget, lendo os mesmos viewmodels) e cursor nas duas
- [x] Ajuste de distância entre as metades (IPD) e margem nas configurações
- [x] Trocar para a câmera traseira ao entrar no modo óculos
- [ ] **Coletar dados com a câmera traseira** dentro do óculos (modo de coleta), juntar ao CSV e retreinar. Registrar em `docs/resultados.md` a acurácia por câmera
- [x] Saída de emergência: punho segurado 3 s **ou** botão de volume sai do modo óculos
- [x] Tela sempre ligada (`wakelock`) e brilho alto no modo óculos
- [ ] Testar conforto: tamanho do texto, posição do cursor, tempo de uso sem enjoo

- 02/12: implementado sem testar no aparelho: app **Modo óculos** na home (entrar/sair, margem e IPD), paisagem `landscapeLeft` em tela cheia, câmera traseira travada em paisagem, shell desenhado nos dois olhos (`Olho` + `_EscopoDoApp` em `shell_view.dart`: viewmodels dos apps num escopo único, só o olho esquerdo registra alvos e gestos, o direito espelha o estado), saída por punho 3 s / botão de volume / botão voltar, tela ligada e brilho máximo pelo canal nativo `palmaos/oculos` (`MainActivity.kt`, sem pacote extra). O arquivo ficou `shell_view.dart` em vez de `stereo_view.dart`. Testado fora do VR Box: funciona.

**Pronto quando:** dentro do VR Box dá para fazer o mesmo roteiro da etapa 7.

---

## Etapa 8b — Câmera nativa e 30 fps

Plano detalhado em [`plano-camera-30fps.md`](plano-camera-30fps.md). Vem antes do mundo 3D: no VR Box a câmera é o que o usuário vê do quarto.

- [x] Fase 0: medir o pipeline atual em profile
- [ ] Fase 1: prova de conceito CameraX (preview HD + análise)
- [ ] Fase 2: trocar a câmera do app inteiro
- [ ] Fase 3: detecção mais rápida
- [ ] Fase 4: cursor previsto entre detecções
- [ ] Fase 5: modo óculos e uso prolongado
- [ ] Fase 6: tabela antes × depois e documentação

## Etapa 9 — Testes, relatório e vídeo

- [ ] Teste com 3–5 pessoas: roteiro fixo (abrir galeria, passar 3 fotos, voltar, tirar foto), medindo tempo e erros. Registrar em `docs/resultados.md`
- [ ] Ajustar `gesture_config.dart` com base nos testes
- [ ] README final: instalação, execução, prints, GIF
- [ ] Relatório: usar os "pontos para o relatório" do notebook e os documentos de `docs/`
- [ ] Vídeo para o YouTube: problema → demonstração no modo suporte → demonstração no VR Box → como o modelo foi treinado → limitações

---

## Convenções

- **Arquitetura:** MVVM + Provider. Views não chamam services diretamente; só viewmodels.
- **Lógica testável:** tudo que não depende de câmera (features, suavização, cursor, máquina de estados) é Dart puro e tem teste.
- **Configuração:** tempos e limiares só em `gesture_config.dart`.
- **Commits:** um por etapa concluída (ou por subtarefa grande), mensagem em português.
- **Nada de fotos de pessoas no Git.**
