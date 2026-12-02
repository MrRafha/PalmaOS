# Modo óculos

## O óculos

O alvo é o óculos do tipo **Google Cardboard / VR Box**: duas lentes e um compartimento onde o celular serve de tela. É o mesmo tipo usado para assistir vídeos 3D e 360° no YouTube.

## Como o PalmaOS usa o óculos

- A tela é dividida ao meio e **a mesma interface é desenhada duas vezes**, lado a lado, uma para cada olho.
- A **câmera traseira** fica virada para a frente do usuário e enxerga as mãos dele.
- O cursor aparece nas duas metades, na mesma posição.

O resultado é uma "tela flutuando na frente dos olhos", controlada pelas mãos. Visualmente é parecido com assistir um vídeo 3D no Cardboard, só que plano.

## O que fica de fora (e por quê)

Um app de VR completo, como o modo Cardboard do YouTube, faz mais três coisas. Elas ficam fora do escopo de propósito:

| Recurso de VR completo | Por que fica de fora |
|---|---|
| **Correção de distorção das lentes** | O SDK do Google Cardboard que faz isso é para Android/iOS nativo e Unity, não para Flutter. Sem a correção, as bordas ficam levemente curvas. Interfaces com margens folgadas minimizam o efeito |
| **Rastreamento da cabeça** (a cena se mexe quando você vira a cabeça) | Exigiria uma cena 3D, e o Flutter não tem um motor 3D maduro para isso |
| **Profundidade real (estéreo)** | O celular tem uma câmera só, e as duas metades mostram a mesma imagem |

Essas são as limitações declaradas do projeto e entram no relatório como trabalhos futuros.

## Cuidados práticos

- **Recorte para a câmera:** confirmar se o óculos usado tem a tampa frontal removível ou um furo para a câmera traseira. Sem isso, o modo óculos não funciona.
- **Desfoque de movimento:** a câmera se mexe junto com a cabeça. Os gestos funcionam melhor com a cabeça relativamente parada e boa iluminação.
- **Testar é trabalhoso:** dentro do óculos não dá para tocar na tela. Por isso o desenvolvimento acontece no **modo suporte**, e existe um atalho para sair do modo óculos (punho segurado por 3 s ou um toque de volume).
- **Aquecimento:** câmera, detecção da mão e tela duplicada ao mesmo tempo esquentam o aparelho. A inferência roda numa taxa limitada (cerca de 10 a 15 frames por segundo) e não a cada frame da câmera.

## Ordem de implementação

1. Tudo funcionando no **modo suporte** (câmera frontal, tela normal).
2. Alternar para a **câmera traseira** e coletar dados nessa perspectiva.
3. Renderizar a interface **duplicada lado a lado**.
4. Ajustes de conforto: margens, tamanho do cursor, brilho.
