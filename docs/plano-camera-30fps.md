# Plano: câmera nativa e 30 fps

Objetivo: **imagem da câmera nítida e fluida (30 fps) em todo momento** e **detecção da mão o mais perto possível de 30 fps**, sem piorar o modelo de gestos. É pré-requisito do mundo 3D: no VR Box, a câmera é o que o usuário vê do quarto, então imagem travada ou borrada é um problema de segurança, não só de estética.

Aparelho de referência: Galaxy M32 (Helio G80, GPU Mali-G52), câmera traseira principal (ID 0, 70°). A ultra-wide (ID 50) é bloqueada pela Samsung para outros apps (sondagem de 02/12/2026: `Unknown camera ID 50`).

## Metas (medidas no M32, `flutter run --profile`, celular fora da tomada com mais de 50% de bateria)

| Métrica | Hoje | Meta | Mínimo aceitável |
|---|---|---|---|
| fps da imagem na tela | igual à detecção (~13) | **30** | 30 |
| Resolução da imagem na tela | 320×240 | **1280×720** | 960×540 |
| fps da detecção da mão | 13 | **30** | 20 + cursor previsto (fase 4) |
| Latência dedo → cursor | ~80 ms | **≤ 60 ms** | ≤ 80 ms |
| Frames da interface acima de 16 ms | não medido | **< 5%** | < 10% |
| Acurácia do modelo no Laboratório | atual | **igual** | igual |
| Após 10 min no modo óculos | não medido | **sem queda de fps** | queda < 20% |

## Por que hoje está em 13 fps (hipóteses a confirmar na fase 0)

1. **Uma resolução para tudo.** O plugin `camera` usa o mesmo tamanho para o preview e para o stream de detecção. Por isso a imagem é 320×240.
2. **A câmera pode estar entregando menos de 30 fps.** O plugin não fixa a faixa de fps da exposição automática; em ambiente interno o Android costuma baixar para 15 fps para clarear a imagem. Se for isso, **nenhuma otimização da detecção passa de 15**.
3. **Medição em modo debug.** O Dart em debug é bem mais lento que em profile/release. Os 13 fps das notas técnicas foram medidos em debug.
4. **Só um frame por vez na detecção** (`FrameThrottle`): 45–55 ms de latência limitam a ~20 fps mesmo sem nenhum outro custo; os 13 indicam custo extra fora do modelo (cópia dos planos YUV pelo canal do plugin, conversão, isolate).

## Arquitetura nova

```
CameraX (Kotlin)
 ├─ Preview 1280×720 ──► SurfaceProducer do Flutter ──► Texture (id) ──► CameraFundo (1 ou 2 olhos)
 ├─ ImageAnalysis 320×240 YUV, KEEP_ONLY_LATEST ──► "pede o próximo" ──► Dart ──► hand_detection
 └─ ImageCapture (foto) ──► arquivo ──► photo_manager (app Câmera)
           mesmo ViewPort / UseCaseGroup: preview e análise com o mesmo recorte
```

Decisões:

- **CameraX em vez de Camera2 puro.** CameraX trata as diferenças entre aparelhos (combinações de saída suportadas, rotação, ciclo de vida) e é o que mais reduz o risco de erro. Onde precisar de controle fino, usa `Camera2Interop` (faixa de fps).
- **Faixa de fps fixa em 30** (`CONTROL_AE_TARGET_FPS_RANGE = [30, 30]`), com fallback para `[15, 30]` se o aparelho recusar. Isso resolve a hipótese 2.
- **Preview direto na textura do Flutter.** A imagem nunca passa pelo Dart, então fica a 30 fps independente do que a detecção estiver fazendo. O mesmo `textureId` pode ser desenhado duas vezes (dois olhos) sem custo de câmera extra.
- **Mesmo recorte no preview e na análise** (`ViewPort` + `UseCaseGroup`). É o que mantém o cursor em cima do dedo: o `coverParaTela` atual continua válido se as duas imagens tiverem o mesmo campo de visão.
- **Frames para o Dart sob demanda (modelo "puxar").** O Kotlin guarda só o frame mais recente; o Dart pede o próximo quando termina o anterior. Nada se acumula na fila e a latência fica mínima.
- **`hand_detection` sem mudança.** O `detectFromCameraImage` aceita qualquer objeto com `width`, `height` e `planes` (`bytes`, `bytesPerRow`, `bytesPerPixel`). Um adaptador Dart (`QuadroCamera`) imita esse formato, então os modelos, o rastreamento e o `FeatureExtractor` continuam os mesmos e **o modelo de gestos não precisa ser retreinado**.

## Fases

Cada fase termina com um critério de "pronto". Se não passar, não seguimos para a próxima.

### Fase 0 — Medir antes de mexer (½ dia)

Sem medir, não dá para saber se a mudança ajudou.

- [x] Instrumentar o pipeline atual com tempos por etapa: chegada do frame, entrada no isolate, detecção, classificação, notificação da interface. Contadores separados para **fps da câmera** (frames recebidos) e **fps da detecção** (frames processados).
- [x] Ler a faixa de fps que a câmera está usando (`adb logcat` / `dumpsys media.camera` com o app aberto).
- [x] Medir em `flutter run --profile`: debug × profile, quarto claro × escuro, carregando × bateria. Feito em profile, claro × escuro, com e sem mão; debug e carregando × bateria ficaram de fora (ver notas técnicas).
- [x] Registrar em `docs/notas-tecnicas.md` (tabela "antes").

**Pronto quando:** sabemos quanto de cada frame é câmera, cópia, detecção e interface, e qual hipótese pesa mais.

**Saída rápida possível:** se só o profile + faixa de fps já levarem a detecção a ~20 fps, a fase 3 fica menor.

### Fase 1 — Prova de conceito nativa (1 dia)

Antes de trocar o app inteiro, um teste isolado na tela "Pontos da mão":

- [x] `PalmaCameraPlugin.kt`: abre a traseira com CameraX, `Preview` numa textura do Flutter, `ImageAnalysis` 320×240 entregando frames por canal.
- [x] Mostrar a textura e o fps da câmera.
- [x] Mandar os frames para o `hand_detection` pelo adaptador `QuadroCamera` e desenhar os pontos sobre a textura HD.

Feito sem o celular (07/12/2026), aguardando teste: app "Câmera nativa" na home (`CameraNativaView`), `PalmaCameraPlugin.kt`, `CameraNativaService`, `QuadroCamera` (com teste). Decisão: **preview 1280×960 e análise 320×240, ambos 4:3** (proporção do sensor). Assim as duas imagens têm o mesmo campo de visão sem `ViewPort`, e o fundo usa o sensor inteiro (campo maior no óculos). A rotação do preview vem do sensor; o botão de girar na tela corrige à mão se estiver errada no M32 (anotar qual giro ficou certo).

Testado no M32 em 11/12/2026: imagem HD a 29+ fps, em pé sem giro extra, pontos alinhados com a mão e detecção de 13,7 para 15–18 fps (ver notas técnicas). Pendente para as próximas fases: interface com 56–75% de quadros lentos e detector ~15 ms mais lento.

**Pronto quando:** imagem HD a 30 fps na tela, pontos da mão aparecendo **alinhados com a mão** na imagem HD e nenhuma regressão nos fps da detecção. Se o CameraX não conseguir preview HD + análise juntos no M32, a alternativa é Camera2 com duas `Surface` (avaliar aqui, antes de investir mais).

### Fase 2 — Trocar a câmera do app (1–2 dias)

- [ ] `CameraService` passa a falar com o plugin nativo: `abrir(direcao, orientacao)`, `fechar`, `textureId`, `tamanhoPreview`, `rotacao`, `stream de QuadroCamera`, `tirarFoto`.
- [x] Orientação: **o app é sempre na horizontal** (decisão de 11/12/2026, travado no `AndroidManifest`); rotação fixa `ROTATION_90` no CameraX.
- [ ] Ciclo de vida: pausar ao ir para segundo plano, reabrir ao voltar, soltar a câmera para a câmera do sistema (Laboratório).
- [ ] `CameraFundo`, `HandPreview` e a miniatura usam `Texture(textureId)` em vez de `CameraPreview`.
- [ ] App Câmera: foto pelo `ImageCapture` em resolução alta (hoje a foto sai do stream baixo), sem flash.
- [x] ~~Frontal continua disponível para depurar.~~ Decisão de 11/12/2026: **só câmera traseira e sem flash**; a frontal e a troca de câmera saíram do app.
- [ ] Remover o plugin `camera` do `pubspec.yaml` se nada mais usar.
- [ ] Testes Dart: adaptador `QuadroCamera` (planos, stride, tamanho) e o mapeamento imagem → tela com preview e análise de tamanhos diferentes.

**Pronto quando:** todos os apps funcionam como antes (roteiro da etapa 7 e 8 no celular), `flutter test` passa e a imagem fica a 30 fps em todos eles.

**Revisão independente:** ao fim desta fase, um agente **Code Reviewer** revisa o plugin Kotlin e a troca de câmera (vazamento de câmera, threads, ciclo de vida, rotação), porque é o código mais difícil de testar automaticamente.

### Fase 3 — Detecção mais rápida (1–2 dias)

Ordem do mais barato ao mais caro; parar quando a meta for atingida:

1. [ ] Medir de novo com a câmera nativa (a cópia dos planos já fica menor e sob demanda).
2. [ ] Ajustar `maxDim` e o tamanho da análise (ex.: 256×192): os modelos usam entradas de 192–224 px.
3. [ ] Garantir que o palm detector só roda quando a mão some (`enableTracking`) e medir o custo de cada um.
4. [ ] Testar de novo GPU (`CompiledModel`) e XNNPACK com mais threads, agora em profile.
5. [ ] **Plano B:** MediaPipe Tasks `HandLandmarker` nativo (GPU) em Kotlin, devolvendo os 21 pontos ao Dart. Exige conferir no Laboratório e com o `features.csv` que os pontos têm a mesma escala e ordem; se as features mudarem, uma coleta curta e retreino.

**Pronto quando:** detecção ≥ 20 fps (meta 30) em profile, latência ≤ 80 ms, e o Laboratório classifica as mesmas fotos de teste do mesmo jeito.

### Fase 4 — Cursor fluido entre detecções (½ dia)

- [ ] O cursor passa a ser desenhado a cada frame da tela (60 Hz), não a cada detecção.
- [ ] Entre detecções, prever a posição com a velocidade do filtro One Euro, limitada a ~50 ms à frente para não "passar do dedo".
- [ ] Constantes novas só em `gesture_config.dart`; testes Dart da previsão.

**Pronto quando:** o cursor parece fluido mesmo com a detecção a 20 fps, sem sair da ponta do dedo ao parar a mão.

### Fase 5 — Modo óculos e uso prolongado (½ dia)

- [ ] Fundo da câmera em cada olho com a textura HD, ocupando o olho inteiro (sem margem preta no fundo, para aproveitar o campo de 70°).
- [ ] Teste de 10 min no VR Box: fps, temperatura (`adb shell dumpsys battery`) e conforto.
- [ ] Se esquentar: baixar a análise para 24 fps mantendo o preview a 30.

**Pronto quando:** 10 min dentro do óculos sem queda perceptível e sem desconforto.

### Fase 6 — Fechamento

- [ ] Tabela "antes × depois" em `docs/notas-tecnicas.md` (entra no relatório).
- [ ] Atualizar `docs/arquitetura.md` (fluxo por frame novo).
- [ ] Marcar as caixas aqui e no plano de implementação; commit por fase.

## Riscos

| Risco | Efeito | Como tratar |
|---|---|---|
| M32 não aceita preview HD + análise + foto juntos | sem foto em alta ou preview menor | CameraX escolhe a combinação; foto liga o `ImageCapture` só na hora (fase 2) |
| Preview e análise com recortes diferentes | cursor fora do dedo | `ViewPort` comum + teste visual na fase 1 com pontos desenhados |
| Câmera recusa 30 fps fixos no escuro | imagem escura ou volta a 15 fps | fallback `[15, 30]`; registrar o comportamento; aceitar 24 |
| Detecção não passa de ~20 fps no Helio G80 | cursor menos responsivo | fase 4 (previsão) e plano B (MediaPipe GPU) |
| Pontos do MediaPipe nativo diferentes dos do `hand_detection` | modelo de gestos erra | só no plano B; validar no Laboratório antes de trocar |
| Aquecimento | fps cai depois de minutos | análise a 24 fps, medir na fase 5 |
| Mudança grande quebra apps que funcionam | regressão | fase 1 isolada; roteiro de teste no celular a cada fase; commit por fase |

## Como dividimos o trabalho

- **Claude:** código (Kotlin e Dart), testes Dart, instrumentação, leitura de logs e medições pelo `adb`.
- **Você:** `flutter analyze`, `flutter test` e `flutter run --profile` no seu terminal, e os testes no celular e no VR Box de cada fase.
- **Agentes da pasta `agency-agents`** (já instalados como agentes do Claude Code), só onde um olhar independente compensa:
  - **Code Reviewer** no fim da fase 2 (plugin Kotlin e ciclo de vida da câmera).
  - **Performance Benchmarker** para conferir o protocolo de medição da fase 0 e a análise "antes × depois" da fase 6.
  - Os de estética e XR (**UI Designer**, **XR Interface Architect**) ficam para o mundo 3D, que vem depois desta etapa.

## Estimativa

Cerca de 5 dias de trabalho. Cabe na semana de 08–14/12 do cronograma, que já está adiantado.
