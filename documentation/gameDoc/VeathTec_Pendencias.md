# VearthIncThreat — Pendências do PRD

Revisão de 09/12/2026 · [PRD de gameplay](VeathTec_PRD.md)

Use esta lista para registrar decisões de design. Marque cada item quando a resposta estiver incorporada ao PRD e, quando aplicável, aos critérios de aceitação da seção 7. A lista registra lacunas do documento, sem avaliar a implementação no jogo.

## 1. Corrigir primeiro

- [x] **Naves (§4).** O trecho termina em “deve aparecer um”. O que aparece após posicionar a nave? Quais são os dois comportamentos anunciados, como o jogador escolhe entre eles e quando pode trocar?
- [x] **Barras de vida (§4).** A nova regra pede feedback visual sem barras, mas a última frase de “Torretas” ainda exige barras para todas as unidades. Remover a frase antiga ou delimitar quais unidades são exceções.
- [x] **Desativação (§4).** O texto diz que um impacto desativa a estrutura, mas também prevê dano contínuo, alerta de vida baixa e destruição. Definir o que acontece no primeiro impacto, ao atingir 20% e ao chegar a zero. Em cada estado, a estrutura ainda bloqueia inimigos? Suas torretas continuam funcionando?
- [ ] **Árvore principal (§6).** Confirmar se a retirada de Debris Salvage, Debris Amount e Debris Piercing é definitiva. Se for, atualizar o resumo e as projeções abaixo. Se for temporária, indicar quais nós entram no cálculo da meta de 30 minutos.

| Indicador | Resumo mantido no PRD | Tabela atual |
| --- | ---: | ---: |
| Nós | 15 | 12 |
| Compras | 33 | 28 |
| Custo total | 6.300 créditos | 5.440 créditos |
| Partidas para financiar a árvore | Cerca de 25 | Cerca de 21,1 em média |
| Duração média por ciclo para atingir 30 min | 74 s | Cerca de 85 s |

Os três nós retirados somavam 5 compras e 860 créditos. A projeção usa a mesma renda inicial de 258,24 créditos por partida citada no PRD. Com renda constante, seriam necessárias 22 partidas inteiras para cobrir o custo. A renda após upgrades ainda precisa ser medida.

## 2. Completar as alterações recentes

### Grade e formação (§§3, 4 e 8)

**Já definido.** A grade inicial é 7×7. O tamanho depende do tipo de missão e a proposta prevê expansão.

- [ ] Atualizar a seção 8 para deixar em aberto apenas os tamanhos posteriores e a regra de expansão. A grade cresce por missão ou por desbloqueio permanente? O que acontece com a formação anterior?
- [ ] Registrar dimensões e rotações permitidas por peça, limites da grade, sobreposição, custo de reposicionamento e alterações permitidas durante a onda.
- [ ] Explicar como os slots fixos do mapa se relacionam com as torretas associadas às naves. O que acontece com o slot e a orientação ao mover ou girar a nave?

### Dano, alerta e recuperação (§4)

**Já definido.** A malha da estrutura pulsa em vermelho sem incluir as torretas. O alerta de 20% usa símbolos intermitentes e som. A nave destruída e suas torretas ficam cinzas.

- [ ] O pulso começa no contato ou apenas quando há perda de vida? Após 1 s sem dano, param só os pulsos ou também o alerta visual e o som? Exemplo para decidir a regra — uma nave com 15% de vida deixa de ser atingida por 2 s. O que permanece visível e audível?
- [ ] Definir se o alerta dispara ao atingir **ou cruzar** 20%, inclusive em um salto de 25% para 15%. Esclarecer se 1 s corresponde à troca entre visível e oculto ou ao ciclo completo. O som toca uma vez ou se repete?
- [ ] Definir como agrupar alertas de várias estruturas e evitar que cada colisão simultânea reinicie o efeito ou sobreponha sons. Registrar a carga esperada e a meta de desempenho.
- [ ] Especificar os estágios de deterioração das naves e a aparência da barreira desativada. O estado destruído encerra os avisos de dano?
- [ ] Unificar “reset de nível”, “próximo ciclo” e “próxima missão”. Uma nova onda recupera alguma defesa? A recuperação restaura toda a vida e reativa as torretas? Manter o power-up como decisão futura até definir seu efeito.

### Inventário e upgrades (§6)

**Já definido.** O save começa com quatro barreiras e quatro torretas normais. Os novos recursos de quantidade aparecem fora da árvore principal.

- [ ] Em `DA_BarrierQTD_T0` e `DA_BarrierQtd_T1`, as quatro barreiras são o total dos quatro níveis ou o ganho por nível? São adicionais às quatro iniciais? Confirmar a ordem dos níveis, os custos de 200 e 80 créditos e a grafia dos IDs.
- [ ] Quando o jogador consegue as primeiras naves? Definir se `DA_AllyShipsQtd_T0` libera as duas primeiras por 300 créditos e onde a compra ocorre, caso entre na progressão atual.
- [ ] Se esses recursos entrarem na árvore, incluir os pré-requisitos e recalcular a duração prevista. A tabela acima considera apenas os nós principais listados hoje.

## 3. Decisões anteriores ainda abertas

| Feito | Seções | Decisão a registrar |
| --- | --- | --- |
| [ ] | 2, 5, 7 e 8 | A derrota ocorre quando a Terra chega a zero HP. Corrigir a seção 2 e decidir quando exibir o fluxo especial, para onde vão as derrotas seguintes e quais créditos permanecem. |
| [ ] | 2, 5 e 8 | Definir número, ordem, composição e intervalo das ondas por missão. Se houver várias, distinguir fim de onda de vitória na missão e indicar quando usar Start Wave. |
| [ ] | 3 e 5 | Preservar as faixas de HP dos Zergs. Definir movimento, velocidade, alvo, dano por impacto, interação com bloqueios e vida inicial da Terra. |
| [ ] | 5 e 6 | Descrever o anel antes dos upgrades. Como o jogador o controla? Quando o ataque automático começa? Qual é o dano, o raio e a frequência inicial? |
| [ ] | 5, 6 e 8 | Registrar alcance, cone, cadência e prioridade de alvo por torreta. Para o laser, conciliar os 10 de dano por segundo da árvore com a frequência de aplicação e a troca de alvo durante o feixe. |
| [ ] | 5 e 7 | Definir velocidade, alcance, duração, raio e dano das bombas. Antes dos 3 s de armação, a bomba atravessa o inimigo ou desaparece sem explodir? |
| [ ] | 2, 6 e 8 | Manter a fórmula do bônus de vitória de 20%. Explicar como se ganham créditos de combate e medir renda e duração do ciclo completo antes e depois das compras. |

## 4. Critérios a acrescentar à seção 7

Após decidir as regras acima, registrar o resultado esperado para cada cenário.

- [ ] Primeira missão com grade 7×7 e transição para a primeira grade maior.
- [ ] Colocação, rotação e troca de comportamento de uma nave com torreta associada.
- [ ] Vários impactos simultâneos na mesma estrutura, seguidos de 1 s sem dano.
- [ ] Vida passando de 25% para 15%, permanecendo baixa e depois chegando a zero.
- [ ] Reinício do nível com barreira e nave desativadas, incluindo o estado das torretas.
- [ ] Save novo, primeira compra de barreiras e primeiro desbloqueio de naves.
