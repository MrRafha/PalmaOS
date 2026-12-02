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
