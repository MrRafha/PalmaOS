# Riscos e limitações

| Risco | Impacto | Plano |
|---|---|---|
| Pacote de landmarks lento ou instável no Flutter | Alto | Testar os dois candidatos na semana 2. Se nenhum servir, usar código nativo Kotlin com MediaPipe via platform channel |
| Óculos sem recorte para a câmera traseira | Alto para o modo óculos | Verificar o óculos logo no início. Se não tiver, abrir a tampa ou usar um modelo com recorte |
| Confusão entre `pinca` e `apontar` | Médio | Coletar bastante pinça "quase fechada", congelar o cursor no início da pinça, ajustar o limiar |
| Comandos falsos durante transições | Médio | Classe `outro`, suavização por 3 frames, intervalo após cada comando |
| Desfoque e mão fora do enquadramento no modo óculos | Médio | Área ativa reduzida, boa iluminação, cabeça parada; documentar no relatório |
| Aquecimento e queda de fps | Médio | Limitar a 10–15 fps, resolução baixa, processar um frame por vez |
| Poucas pessoas no dataset | Médio | Pelo menos 3 pessoas. Divisão por pessoa para medir a generalização de forma honesta |
| Atraso no cronograma | Médio | Modo suporte completo antes do modo óculos |

## Limitações assumidas

- **Não é um sistema operacional:** é um app que funciona como shell por cima do Android.
- **Sem apps de terceiros no MVP:** ao abrir outro app, o PalmaOS vai para segundo plano e o Android corta o acesso à câmera. Controlar o sistema inteiro exigiria um serviço de acessibilidade e um serviço em primeiro plano com câmera, fora do escopo.
- **VR simplificada:** sem correção de distorção, sem rastreamento da cabeça e sem profundidade (ver [modo óculos](modo-oculos.md)).
- **Só Android:** o pacote de landmarks escolhido pode não suportar iOS.
- **Privacidade:** as fotos do dataset são de mãos e não vão para o repositório público. O `features.csv` contém só números.
