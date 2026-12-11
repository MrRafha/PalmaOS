# Notas técnicas

Medições e decisões feitas no aparelho de teste. Atualizar a cada etapa que mexer em câmera ou desempenho.

## Aparelho de teste

- Samsung Galaxy M32 (SM-M325FV), Android, GPU Mali
- Câmeras: traseira (id 0) e frontal (id 1), nível `LIMITED`

## Etapa 1 — câmera + pontos da mão (02/12/2026)

### Rotação do frame

Calculada por `rotationForFrame` (`flutter_litert`) com o app travado em retrato (`DeviceOrientation.portraitUp`):

| Câmera | `sensorOrientation` | Rotação passada ao detector | Pontos em pé? |
|---|---|---|---|
| Frontal | 270° | `cw270` | Sim |
| Traseira | 90° | `cw90` | Sim |

### Desenho sobre o preview

- O preview (`CameraPreview`) fica num `AspectRatio` de `1 / controller.value.aspectRatio` (retrato).
- Os pontos são mapeados com `CoverFitTransform.cover` a partir do tamanho da imagem do detector.
- **Frontal:** o preview vem espelhado, então os pontos são espelhados no desenho (`mirror: true`). Traseira: sem espelhamento.

### Tamanho da imagem e desempenho

| Resolução da câmera | Imagem no detector | Câmera | Motor | fps | Latência |
|---|---|---|---|---|---|
| `medium` (720×480) | 426×640 | traseira | CPU (XNNPACK) | 7 | 91–131 ms |
| `medium` (720×480) | 426×640 | traseira | GPU (CompiledModel) | 5 | 156 ms |
| **`low` (320×240)** | **240×320** | **frontal** | **CPU (XNNPACK)** | **13** | **55 ms** |
| **`low` (320×240)** | **240×320** | **traseira** | **CPU (XNNPACK)** | **13** | **45 ms** |

Conclusões:

- O gargalo era o tamanho do frame (conversão YUV → BGR e cópia para o isolate), não o modelo: os modelos usam entradas de 192–224 px. Com `ResolutionPreset.low` a detecção passou de 7 para 13 fps.
- O `CompiledModel` (GPU) ficou **mais lento** que a CPU neste aparelho. Fica a CPU; o botão de alternar continua na tela de debug para comparar em outros aparelhos.
- `enableTracking: true` no `HandDetector`: o detector de palma só roda para achar uma mão nova.
- Com a mão perto da câmera a confiança ficou em 96–100% mesmo em 240×320. Rever se o alcance da mão ficar curto no modo óculos (etapa 8).
- Medições com o celular carregando. Com bateria baixa (7%) os números caíram; a economia de energia da Samsung reduz o clock.

### Avisos inofensivos no log

- `OpenCV ... could not open directory .../base.apk!/lib/arm64-v8a`: o OpenCV procura plugins opcionais; não afeta a detecção.
- `BufferQueue has been abandoned`: aparece ao fechar ou trocar de câmera.
- Aviso do `photo_manager` sobre o Kotlin Gradle Plugin: só vai importar em versões futuras do Flutter.

## Etapa 8b, Fase 0 — medição do pipeline atual (11/12/2026)

Galaxy M32, câmera traseira, `flutter run --profile`, app na home, cerca de 30 s por cenário. Valores médios das linhas `[medir]` do log, que saem a cada 3 s; a primeira linha de cada sessão (câmera abrindo) foi descartada.

| Cenário | fps da câmera | fps da detecção | Detector: média / p90 | Preparar + classificar | Quadros da interface > 16 ms |
|---|---|---|---|---|---|
| Com mão, claro | 14,6 | 13,8 | 35,4 / 51 ms | < 0,5 ms | 9% |
| Sem mão, claro | 14,6 | 13,8 | 41,7 / 58 ms | < 0,5 ms | 9% |
| Com mão, escuro | 14,6 | 13,7 | 36,5 / 57 ms | < 0,5 ms | 8% |

Faixa de fps da câmera com o plugin `camera` (`dumpsys media.camera`): `preview-fps-range: 5000,30000`. Faixas aceitas pelo M32: `(10,10) (15,15) (15,20) (20,20) (5,30) (30,30)`.

### Leitura

- **A câmera é o teto: 15 fps.** Com a faixa 5–30, a exposição automática fica em 15 fps em ambiente interno, inclusive no claro. Numa medição anterior (mesmo dia, outra luz) ela chegou a 20–23 fps e caiu para 14,6 quando a luz diminuiu. O M32 aceita a faixa fixa `(30,30)`, que é o que a Fase 1 usa. Hipótese 2 do plano confirmada.
- **A detecção acompanha a câmera** (13,7 de 14,6 fps): quase nenhum frame se perde no `FrameThrottle`.
- **O detector leva 35–42 ms por frame, com ou sem mão.** Isso limita a detecção a uns 25 fps mesmo com a câmera a 30. Chegar a 30 depende da Fase 3 (detecção mais rápida) ou da Fase 4 (cursor previsto).
- **Preparar o frame e classificar a pose custam menos de 0,5 ms** juntos: não são gargalo.
- **O modo debug não explicava os 13 fps**: em profile o número é o mesmo. Hipótese 3 descartada.
- **Interface:** 8–9% dos quadros passam de 16 ms, entre a meta (< 5%) e o mínimo aceitável (< 10%).
- Não medidos: debug lado a lado e carregando × bateria. Com o teto de 15 fps vindo da câmera, não mudariam a conclusão.

## Etapa 8b, Fase 1 — prova de conceito da câmera nativa (11/12/2026)

App "Câmera nativa", Galaxy M32, câmera traseira, profile, cerca de 1 min com a mão na frente.

| | Câmera antiga (Fase 0) | Câmera nativa (Fase 1) |
|---|---|---|
| Imagem na tela | 320×240, ~15 fps | HD 4:3, 29+ fps, estável e nítida |
| fps da detecção | 13,7 | 15–18 |
| Detector: média / p90 | 35–42 / 51–58 ms | 48–58 / 75–106 ms |
| Quadros da interface > 16 ms | 8–9% | 56–75% |

- **Rotação:** a imagem abre em pé sem giro extra, então a rotação vinda do sensor está certa no M32. O botão de girar só gira o desenho; não muda a captura.
- **Alinhamento:** os pontos da mão ficam em cima da mão, nos lugares certos. Preview e análise em 4:3 têm o mesmo campo de visão, como previsto.
- **Faixa de fps fixa funciona:** a imagem chega a 29+ fps, contra 14,6 com o plugin `camera`.
- **Custo novo:** a interface perde mais da metade dos quadros e o detector ficou ~15 ms mais lento. Hipótese: CPU e GPU divididas entre compor a textura HD a 30 fps e rodar o detector, mais a tela de depuração redesenhando texto a cada quadro. A imagem não sofre porque a textura é composta fora do Dart. Atacar na Fase 2 (tela enxuta) e na Fase 3 (detecção mais leve).
