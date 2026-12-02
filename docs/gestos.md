# Gestos

## Classes do modelo

O modelo classifica **cada frame** em uma de cinco poses:

| Classe | Pose | Observação |
|---|---|---|
| `aberta` | Mão espalmada, dedos estendidos | |
| `punho` | Mão fechada | |
| `apontar` | Só o indicador estendido | Ativa o cursor |
| `pinca` | Ponta do polegar encostada na ponta do indicador | Clique |
| `outro` | Qualquer outra pose, incluindo transições | Evita comandos falsos |

A classe `outro` é importante: sem ela, o modelo é obrigado a escolher uma das quatro poses mesmo quando a mão está no meio de uma transição, e isso gera cliques e comandos que o usuário não pediu.

## Do frame ao comando

O modelo não decide comandos sozinho. Entre ele e a interface existe uma **máquina de estados** que olha uma sequência de frames:

```text
frame ─► MediaPipe ─► modelo ─► pose + confiança
                                    │
                    confiança < limiar? ──► ignora o frame
                                    │
                   pose estável por N frames? (suavização)
                                    │
                                    ▼
                         MÁQUINA DE ESTADOS ─► comando
```

- **Limiar de confiança:** escolhido no notebook (tabela de cobertura × acurácia).
- **Suavização:** a pose só muda depois de aparecer em 3 frames seguidos. Isso elimina oscilações de um frame só.

## Vocabulário de comandos (MVP)

| Comando | Como detectar |
|---|---|
| **Mover cursor** | Pose `apontar`. O cursor segue o ponto 8 (ponta do indicador) |
| **Clicar** | Transição `apontar` → `pinca` → `apontar` em menos de 600 ms |
| **Rolar / arrastar** | `pinca` mantida por mais de 600 ms, com movimento da mão |
| **Trocar de página** | `aberta` com o pulso (ponto 0) deslocando-se rápido para o lado. Como no toque, a página acompanha a mão: esquerda = próxima, direita = anterior |
| **Voltar** | `aberta` parada por 1 s |
| **Início** | `punho` mantido por 1,5 s |

Os tempos são iniciais e devem ser ajustados nos testes com usuários.

## Cursor

- **Área ativa:** só a região central da imagem da câmera (cerca de 60%) é mapeada para a tela inteira. Assim o usuário alcança as bordas sem tirar a mão do enquadramento.
- **Suavização:** média móvel exponencial na posição, para o cursor não tremer.
- **Clique estável:** ao detectar o início da pinça, a posição do cursor é congelada por alguns frames. Ao fechar a pinça o dedo se mexe, e sem isso o clique sairia no lugar errado.
- **Alvos grandes:** botões e ícones de pelo menos 64 dp, com destaque ao passar o cursor.

## Máquina de estados

```text
                ┌──────────── sem mão / outro ────────────┐
                ▼                                         │
           [OCIOSO] ──apontar──► [CURSOR] ──pinca──► [PINÇA_INÍCIO]
              │  │                  ▲                     │      │
              │  │                  └──── solta < 600 ms ─┘      │ > 600 ms
              │  │                        (CLIQUE)               ▼
              │  │                                          [ARRASTANDO]
              │  └─aberta──► [MÃO_ABERTA] ─ desliza ─► TROCAR PÁGINA
              │                    └──── parada 1 s ──► VOLTAR
              └──punho──► [PUNHO] ── 1,5 s ──► INÍCIO
```

Depois de cada comando há um intervalo curto (cerca de 400 ms) em que novos comandos são ignorados, para um gesto não disparar duas vezes.

## Gestos e o modo óculos

No modo óculos a câmera traseira vê a mão **pelas costas**, de uma perspectiva diferente da câmera frontal. Por isso:

- o dataset precisa ter fotos das **duas perspectivas**;
- a normalização das features (rotação e escala) e o espelhamento no treino ajudam o mesmo modelo a servir aos dois modos;
- o relatório compara a acurácia por perspectiva.
