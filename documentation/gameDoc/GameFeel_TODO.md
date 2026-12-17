# Vearth — tarefas de game feel

O objetivo é que o jogador saiba onde pode construir, reconheça quando uma ordem foi aceita e consiga acompanhar o resultado durante a onda.

Este plano parte da leitura do código. Todas as tarefas estão abertas. As durações são valores iniciais para comparação manual. As mudanças de regra em GF-03 e GF-04 são propostas de design.

Comece por GF-01 e GF-02. Juntas, elas permitem avaliar se o jogador aprende a configurar uma torre sem ajuda. Marque cada tarefa após implementar e validar o critério de aceite.

## P0 — Clareza dos comandos

- [x] **GF-01 — Mostrar a instrução correta no rodapé da grade**

O rodapé padrão explica a relação entre distância e abertura, mas fica oculto nas fases da grade. A grade escreve sua própria instrução a cada quadro.

- Exibir “Arraste a alça para mirar. Afaste para fechar o cone e aproxime para abrir.”
- Ao soltar, exibir “Clique fora da alça para confirmar. Botão direito cancela.”
- Atualizar por mudança de estado e preservar mensagens de recusa até o próximo gesto relevante. Padronizar em português as mensagens de preparação, inclusive restauração de layout.
- **Aceite** — Na mesma fase, passar por seleção, tentativa inválida, encaixe, ajuste e confirmação. O texto acompanha cada etapa e a recusa permanece legível.
- **Arquivos** — [Controlador da grade](../../src/prototypes/grid_combat/grid_combat_controller.gd) e [preparação](../../src/main/preparation_controller.gd).

- [x] **GF-02 — Exibir o ângulo junto à alça**

- Mostrar em graus a abertura efetiva retornada por `get_cone_angle()`. Destacar a alça ao passar o cursor e ao arrastar. Indicar os limites mínimo e máximo.
- Manter a alça sincronizada com o apontamento. Verificar se sua área clicável continua confortável na menor escala de exibição.
- **Aceite** — Aproximar a alça amplia o ângulo e afastá-la reduz. O valor acompanha o setor até os limites. Soltar sobre o rodapé encerra o arraste. Confirmar ou cancelar remove o indicador.
- **Arquivos** — [Gizmo de mira](../../src/main/turret_aim_gizmo.gd) e [torre](../../src/entities/barrier_turret.gd).

- [x] **GF-03 — Unificar a troca de ferramenta durante o ajuste**

Hoje, selecionar outra torre disponível cancela o ajuste pendente. Iniciar o posicionamento de uma estrutura pode confirmá-lo. A proposta é usar a mesma regra para as duas trocas.

| Estado atual | Trocar para uma ferramenta disponível | Botão direito |
|---|---|---|
| Prévia solta | Descartar prévia sem custo | Descartar prévia sem custo |
| Torre recém-encaixada | Confirmar o ajuste sem novo desconto | Remover e devolver uma unidade |
| Edição de torre existente | Salvar a nova orientação | Restaurar a orientação anterior |

- Reutilizar `commit_pending_layout_changes()` após validar a nova ferramenta. Manter a configuração atual se a nova seleção for recusada.
- **Aceite** — Repetir a tabela com outra torre e com uma estrutura. Conferir estoque, orientação e layout após reabrir a missão.
- **Arquivos** — [Preparação](../../src/main/preparation_controller.gd) e [grade](../../src/prototypes/grid_combat/grid_combat_controller.gd).

- [x] **GF-04 — Permitir desfazer a devolução coletiva com R**

- Guardar o último conjunto confirmado antes da devolução. Exibir “Torres devolvidas · Desfazer” até a próxima alteração de layout ou início da onda.
- Restaurar tipos, vagas, orientações e estoque em uma única operação. Persistir o layout restaurado.
- **Aceite** — Com duas torres configuradas de formas diferentes, pressionar R, desfazer e reabrir a missão. Ambas mantêm os ajustes originais. A opção expirada não altera uma configuração posterior.
- **Arquivos** — [Preparação](../../src/main/preparation_controller.gd), [grade](../../src/prototypes/grid_combat/grid_combat_controller.gd) e [persistência](../../src/core/grid_layout_store.gd).

- [x] **GF-05 — Explicar impedimentos antes do clique**

- Aproveitar a mensagem de `_placement_reason()` ao mover a prévia. Mostrar junto ao cursor o motivo da recusa e realçar o trecho conflitante quando houver uma patrulha.
- **Aceite** — Apontar uma área ocupada, uma área fora do limite e uma rota reservada. O motivo aparece antes do clique e desaparece ao voltar a uma posição livre. A tentativa inválida preserva o estoque.
- **Arquivos** — [Grade](../../src/prototypes/grid_combat/grid_combat_controller.gd) e [tabuleiro](../../src/prototypes/grid_combat/grid_board.gd).

## P1 — Encaixe, movimento e som

- [x] **GF-06 — Realçar a entrada e a saída do encaixe magnético**

- Ao entrar no encaixe, pulsar a borda dourada por 120 ms e manter um contorno estável. Ao sair, dissipar em 80 ms. Indicar quando Shift suspende o encaixe.
- **Aceite** — Manter o cursor parado gera um único pulso. Alternar Shift libera e recupera o encaixe sem deslocamento visual residual.
- **Arquivos** — [Grade](../../src/prototypes/grid_combat/grid_combat_controller.gd) e [tabuleiro](../../src/prototypes/grid_combat/grid_board.gd).

- [x] **GF-07 — Dar peso à instalação sem atrasar o próximo comando**

- Animar somente o modelo visual da estrutura de 94% para 105% e depois 100% da escala original em cerca de 180 ms. Preservar a mola de rotação, a ocupação e os pontos de montagem.
- Nas torres, aproveitar o pulso ciano existente de 210 ms. Manter o contorno durante o ajuste e liberar a alça imediatamente.
- **Aceite** — Girar com A/D, confirmar ainda em movimento e selecionar uma vaga imediatamente. A posição aceita coincide com a prévia. Reposicionar várias vezes não acumula escala nem deslocamento.
- **Arquivos** — [Grade](../../src/prototypes/grid_combat/grid_combat_controller.gd), [estrutura](../../src/entities/barrier.gd) e [efeitos](../../src/core/mass_enemy_feedback.gd).

- [x] **GF-08 — Antecipar a patrulha com uma nave translúcida**

- Usar o trajeto e a velocidade da simulação para mostrar sentido, percurso e tempo de volta durante a edição. Atualizar a prévia ao mover as alças.
- Diferenciar uma rota bloqueada e retirar a prévia ao cancelar, confirmar ou iniciar a onda.
- **Aceite** — Comparar a prévia com uma volta real. Sentido e percurso coincidem. A nave translúcida não ocupa espaço, dispara ou interfere na seleção.
- **Arquivos** — [Grade](../../src/prototypes/grid_combat/grid_combat_controller.gd) e [rota](../../src/prototypes/grid_combat/grid_ship_route.gd).

- [x] **GF-09 — Criar sons de interação e construção**

- Diferenciar seleção, encaixe, instalação, confirmação, cancelamento e recusa. Reproduzir uma vez por evento. Limitar repetições durante A/D e arraste contínuo.
- **Aceite** — Montar cinco estruturas em sequência. Cada instalação gera uma confirmação identificável. Manter o cursor parado não repete sons. Com áudio desligado, os estados continuam legíveis.
- **Arquivos** — [Preparação](../../src/main/preparation_controller.gd) e [grade](../../src/prototypes/grid_combat/grid_combat_controller.gd).

Testes de campanha de encaixe e conflito entre rotas permanecem abertos.

## P2 — Leitura do combate em massa

- [x] **GF-10 — Diferenciar acerto, destruição e explosão de mina**

- Experimentar um flash curto para acerto e fragmentos divergentes para destruição. Preservar o anel das minas para comunicar a área afetada. Evitar congelamento global em eventos rotineiros.
- Reutilizar o sistema de efeitos com capacidade limitada. Preservar a prioridade de eventos importantes e evitar efeito duplicado no golpe letal.
- **Aceite** — Em uma onda densa e sem áudio, distinguir os três eventos pela forma e pelo movimento. Com efeitos saturados, dano e recompensas permanecem iguais.
- **Arquivos** — [Efeitos em massa](../../src/core/mass_enemy_feedback.gd) e [minas](../../src/entities/turret_miner.gd).

- [x] **GF-11 — Sincronizar a reação do planeta com a perda de vida**

- Disparar uma reação atmosférica breve quando o HP cair e destacar a perda na barra. Usar o mesmo limite crítico de 25% do HUD. Manter o escudo desativado conforme a regra atual.
- O combate em massa entrega dano agregado. Para localizar o efeito, preservar a posição dos impactos relevantes separadamente, sem aplicar o dano duas vezes. Na ausência de posição, usar um pulso geral.
- **Aceite** — Comparar impactos com dano, invulnerabilidade e passagem pelo limite crítico. A reação de perda de HP só ocorre quando a vida diminui. O efeito transitório se dissipa mesmo sob impactos sucessivos.
- **Arquivos** — [Planeta](../../src/entities/player_planet.gd), [combate em massa](../../src/core/mass_enemy_runtime.gd) e [HUD](../../src/ui/hud.gd).

- [x] **GF-12 — Diferenciar ciclos das torres e limitar sons simultâneos**

- Preservar o recuo alternado do Blaster, a pulsação sustentada do Laser e a preparação mecânica da Miner. Associar os sons às fases já existentes e limitar repetições por categoria.
- Priorizar dano planetário e comandos do jogador durante picos de atividade.
- **Aceite** — Observar cada tipo isoladamente e depois em grupo. Os sinais acompanham o ciclo real. O som de dano planetário permanece distinguível durante uma onda intensa.
- **Arquivos** — [Animações das torres](../../src/assets/3d/prefabs/turrets/turret_feedback.gd) e [torre](../../src/entities/barrier_turret.gd).

- [ ] **GF-13 — Avaliar custo e conforto dos efeitos**

- Comparar a mesma onda antes e depois de GF-10 a GF-12. Registrar resolução, densidade, tempo de quadro, chamadas de desenho e variação de `dropped_effects` no trecho.
- Em caso de saturação, reduzir efeitos comuns primeiro. Disponibilizar redução de flashes e manter os sinais de estado distinguíveis por forma.
- **Aceite** — Registrar os resultados das duas versões. Repetir com flashes reduzidos e confirmar que dano planetário, áreas de efeito e comandos continuam identificáveis.
- **Referências** — [Efeitos](../../src/core/mass_enemy_feedback.gd) e [roteiro de combate em massa](../testesTecnicos/MASS_ENEMY_PLAYTEST_PARITY.md).

### Medição inicial de GF-13

Cenário de 10.000 inimigos, câmera inicial e mesma formação de duas torres. Janela 1280 × 720, Godot 4.7.2, D3D12 Forward+ e RTX 4060. Amostra de quatro segundos a partir do quarto segundo da onda. Tempo de quadro pelo monitor de processamento do Godot.

| Versão | Inimigos ativos | Mediana | p95 | Chamadas de desenho (mediana) | Δ dropped_effects |
|---|---:|---:|---:|---:|---:|
| Antes de GF-10 a GF-12 | 8.519–9.995 | 4,19 ms | 8,77 ms | 25 | 0 |
| P2 com flashes padrão | 8.524–10.000 | 9,75 ms | 11,11 ms | 27 | 0 |
| P2 com flashes reduzidos | 8.524–10.000 | 9,37 ms | 10,21 ms | 27 | 0 |

A mediana subiu nesta comparação. A inspeção gráfica confirmou as formas dos efeitos e a reação do planeta. A captura de áudio confirmou saída de som e a prioridade do dano planetário. A GF-13 segue aberta para investigar o custo e repetir a avaliação de conforto em uma onda densa.

## P3 — Progressão

- [ ] **GF-14 — Diferenciar compra comum e nível máximo**

- Experimentar 180–250 ms nas compras comuns. Reservar a animação de aproximadamente 500 ms e o acabamento em losango para o último nível. Exibir o valor anterior e o novo quando o atributo for numérico.
- **Aceite** — Comprar níveis consecutivamente. O valor e o saldo acompanham cada compra. A rotação termina na pose correta mesmo com cliques rápidos. Uma compra recusada não toca o efeito de sucesso.
- **Arquivos** — [Item de upgrade](../../src/ui/upgrade_slot_ui.gd) e [gerenciador](../../src/autoloads/upgrade_manager.gd).

- [ ] **GF-15 — Mostrar os caminhos liberados na árvore**

- Após uma compra, iluminar brevemente as conexões para os nós que acabaram de ficar disponíveis. Distinguir desbloqueio de disponibilidade financeira.
- **Aceite** — Comprar um pré-requisito parcial e depois o último requisito. Apenas a segunda compra destaca o caminho liberado. O nó sem saldo suficiente comunica essa condição.
- **Arquivos** — [Árvore](../../src/ui/skill_tree.gd) e [item de upgrade](../../src/ui/upgrade_slot_ui.gd).

## Roteiro de validação manual

Para cada comparação, manter missão, câmera, resolução, dispositivo e tarefa. Mudar uma variável por vez. Registrar separadamente o que ocorreu e a impressão de quem jogou.

| Sessão | Procedimento | O que registrar |
|---|---|---|
| Preparação | Encaixar, ajustar e cancelar uma torre nova. Repetir confirmando. Depois editar e cancelar. | Contagem antes/depois, orientação final e momento em que o ajuste ficou claro. |
| Grade | Aproximar duas peças, alternar Shift, girar com A/D e tentar sobrepor uma patrulha. | Correções de posição e motivo percebido antes do clique. |
| Onda | Assistir ao mesmo trecho com e sem som. Repetir com efeitos reduzidos. | Eventos confundidos, legibilidade do planeta e métricas de GF-13. |
| Progressão | Comprar níveis comuns e o último nível, depois inspecionar o próximo nó. | Ganho percebido e caminho identificado sem ajuda. |

Pergunta ao fim de cada sessão — “Em que momento você soube que podia passar para a próxima ação?”
