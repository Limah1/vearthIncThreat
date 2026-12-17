# Guia de tamanhos da construção

Use **u** como unidade de projeto no plano XZ. Na missão inicial, 1 u equivale a 92 unidades do mundo. A régua abaixo do indicador de ângulo mostra essa distância na câmera atual.

| Elemento | Medida em u | Medida inicial no mundo |
| --- | --- | --- |
| Área de construção | Ø 11 | Ø 1012 |
| Reserva central do planeta | Ø 1 | Ø 92 |
| Nave aliada | 0,9 × 1,9 | 82,8 × 174,8 |
| Barreira reta | 0,9 × 2,9 | 82,8 × 266,8 |
| Barreira giratória | Ø 1,9 | Ø 174,8 |

As medidas correspondem à área ocupada. Nas peças retangulares, a largura vem antes do comprimento. A posição gravada é o centro da peça em relação ao centro da arena.

## Construção

- Cada marca na borda representa 10°. As quatro marcas maiores indicam quartos de volta.
- A e D giram em sentidos opostos. Segure por 0,32 s para repetir a cada 0,105 s.
- A prévia indica em ciano uma posição livre, em dourado um encaixe e em vermelho uma posição bloqueada. Shift suspende o encaixe.
- O encaixe atrai o centro da peça a até 0,55 u da posição de conexão. Para montar curvas, escolha o ângulo e aproxime as pontas.
- Para um corredor de 1 u livre entre duas barreiras paralelas, deixe 1,9 u entre seus eixos. Patrulhas precisam de espaço adicional nas pontas para a manobra de retorno.

## Referências para novas peças

As proporções ficam em `SIZES` no arquivo `src/prototypes/grid_combat/grid_combat_controller.gd`. O valor `cell_size` da missão define a conversão para unidades do mundo. O raio de construção usa metade da menor dimensão configurada, preservando as expansões da campanha.
