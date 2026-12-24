# VearthIncThreat — PRD de gameplay

## 1. Proposta

VearthIncThreat é um tower defense incremental de temática espacial, desenvolvido em Godot. O jogador defende a Terra de hordas de inimigos e ameaças incomuns. A preparação traz a influência de RTS e de batalhas navais espaciais para a escolha da formação, da posição e da orientação das defesas. Entre missões, os upgrades aumentam a capacidade defensiva do jogador.

Este PRD define a direção de arte, o conteúdo jogável e as regras de missão, posicionamento, combate, ondas, recompensas e progressão.

### Direção de arte

O jogador acompanha a defesa da Terra pelo **VEARTH OS**, um terminal de comando espacial retrofuturista. A pixel art do campo de batalha e os instrumentos da interface compartilham formas geométricas, contornos nítidos e alto contraste. Os menus usam placas retangulares, bordas finas e comandos curtos em tipografia monoespaçada. O brilho fica concentrado em fontes de luz, como LEDs, disparos e motores.

No campo de batalha, o fundo quase preto e as estrelas discretas dão destaque às silhuetas. A proa das naves e a direção das armas devem ser reconhecíveis à escala de jogo. Na preparação, o contorno branco identifica a peça selecionada. Setas, alças e cones mostram o sentido da patrulha e o alcance das armas sem encobrir as peças.

| Paleta de referência | Aplicação |
| --- | --- |
| Preto `#0C0E0E` e grafite `#242625` | Fundo do terminal e superfícies dos botões. |
| Marfim `#F2F1E8` e cinza `#9E9F99` | Texto, ação principal, bordas e relevos. |
| Âmbar `#FFD252` | Alertas, ação de saída e destaque de melhorias no nível máximo. |
| Ciano `#42DEEC` | Conexões entre melhorias. |
| Branco `#FFFFFF` sobre preto `#090909` | Dígitos de LED, textos e segmentos acesos do visor de vida. |

#### Aplicação nas telas

- **HUD de combate.** A integridade da Terra aparece em um visor 3D com a mesma carcaça de marfim gasto, grafite e metal envelhecido do computador VEARTH OS. Sobre o vidro escuro, uma barra de 24 segmentos brancos abaixo dos números mostra a fração de vida restante. O último segmento aceso admite preenchimento parcial. Dígitos de sete segmentos formados por pontos exibem a vida atual e máxima, por exemplo, `41/65 HP`. Em estado crítico, o visor indica `CRÍTICA`, destaca a borda em branco e pulsa suavemente. Com **Reduzir flashes** ativo, o texto e a borda mantêm o aviso sem pulsação.
- **Árvore de habilidades.** Cada nó exibe somente o ícone, sem placa, moldura permanente, anel ou legenda. As conexões terminam antes da arte. O ícone ganha escala ao receber foco e fica dourado no nível máximo. Nome, descrição, nível, efeito e custo aparecem no painel de detalhes ao passar o cursor ou navegar pelo teclado.
- **Pausa.** O jogo escurece ao fundo. O painel apresenta, em ordem, **Retomar [Esc]**, **Reiniciar missão**, **Opções** e **Sair do jogo**. A primeira ação usa marfim e a saída usa âmbar. O painel dispensa cabeçalho, número da missão, cronômetro e contagem de abates.

## 2. Fluxo de jogo

**Selecionar missão → preparar defesas → iniciar onda → resolver combate → ver resultado → fazer upgrades → selecionar missão.**

| Etapa | Requisito |
| --- | --- |
| Seleção de missão | O jogador escolhe uma missão e entra no mapa correspondente. |
| Preparação | O jogador posiciona barreiras, naves e torretas conforme as regras do mapa. |
| Início da onda | A ação **Start Wave** inicia a onda quando o jogador termina a preparação. |
| Combate | A onda envia ameaças contra a defesa da Terra. As torretas atacam segundo as regras de cada tipo. |
| Vitória | A Terra precisa continuar com vida depois que toda a onda tiver chegado e suas ameaças tiverem sido resolvidas. O resultado mostra a vitória e o bônus em créditos. |
| Derrota | O GDD descreve uma contagem de ameaças abatidas seguida de acesso à árvore de habilidades na primeira vez. O gatilho exato e o fluxo das derrotas seguintes estão em aberto. |
| Progressão | O jogador faz upgrades entre missões e retorna à seleção. A relação entre o bônus em dinheiro e o custo dos upgrades está em aberto. |

## 3. Conteúdo jogável

| Elemento | Conteúdo definido |
| --- | --- |
| Missões | Cada nível tem uma grade própria e slots de torreta definidos no mapa. |
| Defesas posicionáveis | Barreiras e naves ocupam uma área da grade de acordo com o tamanho de cada peça. |
| Torretas | Simples, laser e bombas. Cada tipo tem uma regra de ataque própria. |
| Ameaças | Hordas espaciais com variedade de ameaças como direção de conteúdo. O catálogo de inimigos e a composição das ondas estão em aberto. |
| Progressão | Upgrades entre missões e uma árvore de habilidades no fluxo descrito para a primeira derrota. |

## 4. Preparação e posicionamento


O posicionamento das  barreiras e naves vão depender de um GRID, que será definidor pelo tipo de missão, a ideia é que o GRID se expanda no game.
O GRID inicial do game deve ser 7X7.

### Barreiras e naves

1. O jogador seleciona a peça pelo ícone correspondente.
2. Um controle de rotação fica disponível antes de confirmar a colocação na grade.
3. A peça ocupa as células definidas pelo seu tamanho na orientação escolhida.
4. Ao reposicionar uma peça já colocada, o jogador também pode alterar sua rotação.
5. Barreiras apenas serão recuperadas depois do reset de nivel ou depois de um power-up ( a ser definido futuramente)

Visual Feedback de dano:
	Não vamos utilizar barras de vida, o feedback precisa ser visual. Quando inimigos tocarem nas estruturas elas devem  ter o comportamento de pulsar vermelho na mesh (sem incluir as torretas associadas)  quando estiverem com 20% da vida deve aparecer em frente a elas alguns simbolos de atenção que vão aparecer e sumir num intervalor de 1 segundos, temos que ter um feedback sonoro para este marcador). Esse comportamento de feedback de dano só vai parar depois que a estrutura passar 1 segundo sem receber dano, precisamos de um comportamento otimizado para dano continuo visto que são muitos atores colidindo com as estruturas.

	 Barreira	
			Visual: precisamos que quando as barreiras sejam destruídas pelos inimigos, elas fiquem desativadas até o inicio do próximo ciclo/missão ou power-up que as ative novamente.


    Naves 
		    Visual: As naves são inspiradas em Star Trek / Mini-Iates Iates de Luxo e transatlanticos. Naves terão estados de deterioração, quando forem completamente destruídas devem estar cinzas (assim como as torretas associadas a elas) Assim como as barreiras devem também ficar desativadas até o inicio do próximo ciclo/missão ou power-up que as ative novamente.

### Patrulha das naves aliadas

Durante a preparação, o jogador coloca uma nave em duas células livres. Selecionar uma nave posicionada mostra o contorno branco de sua rota, sem setas. **MOVE** permite reposicioná-la. Durante o reposicionamento, o contorno acompanha a peça em branco quando a rota está livre, e **A/D** gira a nave e a rota em passos de 90°.

A patrulha usa um percurso retangular de **3 × 7 células** por padrão. A posição de colocação da nave ancora o lado mais próximo do retângulo. A nave se alinha a esse lado com a proa no sentido da marcha. Inverter o sentido mantém o centro da nave e o contorno na mesma posição.

Com a nave selecionada, o jogador arrasta as três alças para ampliar as laterais ou ajustar a profundidade em passos de uma célula. O lado de partida permanece ancorado. Ao soltar uma alça, um ajuste válido é salvo no layout. Se o ajuste atingir uma célula bloqueada, o percurso volta às dimensões anteriores e o painel informa o bloqueio.

**PATRULHA** abre uma faixa de ícones ao lado de **MOVE**. **↻** escolhe o sentido horário, **↺** escolhe o anti-horário e **■** mantém a nave estacionária. A escolha de sentido desenha setas sobre o percurso. **✓** confirma e grava o modo no layout junto com a posição e a orientação de colocação.

A validação do percurso considera as células da rota, os limites da grade, a área reservada ao planeta e as células ocupadas por outras peças. O painel informa o primeiro bloqueio. Se outro bloqueio impedir a confirmação do modo de patrulha, o painel informa o motivo e mantém a edição aberta. Ao concluir o reposicionamento de uma nave cuja rota ficou bloqueada, a nave assume o modo estacionário na nova posição.

**Prioridade entre patrulhas.** Uma rota confirmada reserva as células do seu trajeto para a nave que a confirmou. Se o jogador confirmar outra patrulha que compartilhe uma dessas células, a primeira rota é preservada e a outra nave fica estacionária. Ao carregar um layout antigo com rotas sobrepostas, a primeira nave na ordem do layout mantém a rota e as seguintes que entrarem em conflito ficam estacionárias.

A nave só começa a patrulhar após **Start Wave**. Ela repete o ciclo no sentido confirmado e leva suas torretas montadas. Se um trecho ficar bloqueado durante a onda, a nave para na última posição válida.

### Torretas

1. O jogador seleciona o tipo de torreta e escolhe um slot do mapa.
2. A colocação só pode ser confirmada em um slot de torreta.
3. Após o posicionamento, o cone de cobertura indica a direção do ataque e permite escolher a orientação da torreta.


## 5. Combate e ondas


Zergs são os primeiros inimigos. O HP inicial de cada Zerg é sorteado dentro da faixa da missão. O Level 1 usa 1 a 2 HP e o Level 2 usa 1 a 4 HP.

| Torretas | Comportamento | Parâmetros do GDD |
| --- | --- | --- |
| Simples | Dispara projéteis em intervalos regulares. Cada projétil causa dano ao atingir o alvo. | 1 de dano inicial por projétil. Intervalo a definir. |
| Laser | Emite um feixe vermelho que atinge o primeiro inimigo em sua trajetória. Quando esse inimigo é destruído, o feixe continua pela mesma trajetória durante o tempo de ativação restante. | 5 s de atividade, 10 s de recarga e valor de dano 10. A frequência de aplicação do dano está em aberto. |
| Bombas | Dispara bombas com velocidade variável. Cada bomba passa por um período de armação e, depois desse período, explode em área ao entrar em contato com um inimigo. | 3 s de armação após o disparo. A relação entre a velocidade da bomba e o alcance da torreta precisa ser definida. |

A missão usa ondas para apresentar as hordas. A contagem de ameaças abatidas alimenta o resultado de derrota descrito no fluxo inicial. A vitória exige concluir a onda com a Terra viva. Inimigos que atinjam a Terra saem da onda e seu impacto não conta como abate. Se a Terra perder toda a vida, a missão termina em derrota. A composição e o ritmo das ondas e a movimentação dos inimigos ainda precisam ser definidos por design.

## 6. Recompensas e progressão

O jogador já vai começar com 4 barreiras e 4 torretas normais no seu save.


- **Bônus de vitória.** A vitória concede um bônus em dinheiro associado à missão e apresenta o valor no resultado. O bônus inicial é de 20% dos créditos de combate, arredondado para o inteiro mais próximo.
- **Upgrades entre missões.** O jogador pode melhorar suas defesas antes de escolher a próxima missão.
- **Árvore de habilidades.** A árvore faz parte da progressão e aparece após o resultado de derrota no fluxo inicial descrito pelo GDD. Os ramos, custos e pré-requisitos da árvore principal estão descritos abaixo.



### Árvore de habilidades e ritmo de progressão

A meta inicial de balanceamento é completar a progressão em cerca de 30 minutos, contando preparação, combate, resultado e compras. Os 12 nós com pré-requisitos documentados somam 28 compras e 5.440 créditos. Com os 8 recursos adicionais da tabela, o catálogo soma 42 compras e 6.917 créditos se todos forem incluídos na progressão. A [amostra de 200 partidas](../testesTecnicos/wave_economy_results.json) registrou 258,24 créditos por partida com equipamento inicial. Nessa renda, o catálogo inteiro equivale a cerca de 27 partidas, ou cerca de 67 segundos por ciclo para atingir a meta de 30 minutos. A estimativa depende da duração dos ciclos e da renda depois das compras.

- **Primeira escolha.** Os cinco nós iniciais custam de 70 a 200 créditos. O jogador pode combinar dois upgrades básicos ou desbloquear uma arma especializada após a primeira vitória do Level 1 na faixa observada no benchmark.
- **Especialização.** Os ramos de anel, Defense Blaster, laser, bombas e defesa da Terra têm pré-requisitos próprios. O jogador pode reforçar o que faltou na última tentativa do Level 2 e voltar à missão sem comprar os outros ramos.
- **Conclusão.** Os ranks finais concentram o custo e permitem completar os ramos em paralelo às tentativas de sobreviver ao Level 2. A meta de duração se refere à árvore completa. Uma vitória no Level 2 pode acontecer antes.

Os preços são por compra. Quando há um pré-requisito especificado, o design exige pelo menos um rank do nó indicado. A [configuração atual da árvore principal](../../src/resources/skill_trees/MainSkillTreeConfig.tres) lista somente **Turret Damage**. Os demais recursos ficam na [pasta de upgrades](../../src/resources/upgrades).

| Elemento afetado            | Nó                           | ID persistente                 | Custos em créditos | Efeito                                                              | Pré-requisito no design      |
| --------------------------- | ---------------------------- | ------------------------------ | -----------------: | ------------------------------------------------------------------- | ---------------------------- |
| Anel do jogador             | Ring Damage                  | `DA_ClickDamage_T0`            |    100 / 330 / 690 | +1 de dano por rank nos ataques manuais e automáticos do anel.      | Disponível no início         |
| Anel do jogador             | Ring Speed                   | `DA_ClickSpeed_T0`             |     90 / 150 / 220 | +10% de frequência do anel automático por rank, com efeito composto | Ring Damage                  |
| Anel do jogador             | Ring Radius                  | `DA_ClickRadius_T0`            |     90 / 140 / 190 | +3 de raio por rank nos ataques manuais e automáticos do anel.      | Ring Damage                  |
| Anel do jogador             | Click Damage x3              | `DA_ClickDamage_T1`            |                  5 | Triplica o dano base do anel manual e automático.                   | A definir                    |
| Anel do jogador             | Click Damage x3              | `DA_ClickDamage_T2`            |                 20 | Triplica o dano base do anel manual e automático.                   | A definir                    |
| Anel do jogador             | Auto Clicker                 | `DA_ClickSpeed_T1`             |                  7 | +5% de frequência do anel automático.                               | A definir                    |
| Anel do jogador             | Click Radius                 | `DA_ClickRadius_T1`            |                  7 | +20% no raio segundo o recurso. O código soma 0,2 unidade ao raio.  | A definir                    |
| Anel do jogador             | Click Radius                 | `DA_ClickRadius_T2`            |                 18 | +20% no raio segundo o recurso. O código soma 0,2 unidade ao raio.  | A definir                    |
| Defense Blaster             | Defense Blaster Attack Speed | `DA_DefenseBlasterAttackSpeed_T0` |               80 / | +10% de cadência por rank, com efeito composto                      | Disponível no início         |
| Defense Blaster             | Turret Damage                | `DA_DefenseBlasterDamage_T0`   |       80/ 150/ 220 | +1 de dano por projétil da Defense Blaster por rank                 | Defense Blaster Attack Speed |
| Torreta laser               | Laser Turret                 | `DA_UnlockLaserTurret_T0`         |                190 | Libera uma torreta laser                                            | Disponível no início         |
| Torreta laser               | Laser Cooldown Reduction     | `DA_LaserCooldownReduction_T0`    |     85 / 135 / 190 | Reduz a recarga de 10 s em 1 s por rank                             | Laser Turret                 |
| Torreta laser               | Laser Damage                 | `DA_LaserDamage_T0`               |                150 | Eleva o dano do laser de 10 para 15 por segundo                     | Laser Turret                 |
| Torreta de bombas           | Turret Miner                 | `DA_UnlockTurretMiner_T0`         |                200 | Libera duas torretas de bombas                                      | Disponível no início         |
| Torreta de bombas           | Mine Radius                  | `DA_MinerRadius_T0`               |          120 / 150 | +10 de raio de explosão por rank, até 30                            | Turret Miner                 |
| Terra                       | Planet HP                    | `DA_PlanetHP_T0`               |     70 / 110 / 170 | +5 HP máximos da Terra por rank                                     | Disponível no início         |
| Terra                       | Planet Fortification         | `DA_PlanetHP_T1`               |          180 / 270 | +15 HP máximos da Terra por rank                                    | Planet HP                    |
| Barreiras posicionáveis     | Barriers T0                  | `DA_BarrierQTD_T0`             |            200 × 4 | +1 barreira disponível por rank, até 4, conforme o recurso.         | A definir                    |
| Barreiras posicionáveis     | Barriers T1                  | `DA_BarrierQtd_T1`             |             80 × 4 | +1 barreira disponível por rank, até 4, conforme o recurso.         | A definir                    |
| Naves aliadas posicionáveis | Ally Ships                   | `DA_AllyShipsQtd_T0`           |                300 | Libera 2 naves aliadas conforme o recurso.                          | A definir                    |

Na preparação, os desbloqueios de laser e bombas controlam a disponibilidade das respectivas torretas. As barreiras e naves disponíveis vêm das instâncias do mapa. Os recursos de quantidade de barreiras e naves descrevem aumentos de disponibilidade, mas a preparação ainda não usa essas categorias.


## 7. Critérios de aceitação

| Sistema | Comportamento esperado |
| --- | --- |
| HUD | A vida atual e a máxima permanecem legíveis com três dígitos cada. A barra acompanha a proporção de vida após dano, cura e alterações no HP máximo. Com flashes reduzidos, o estado crítico continua identificável sem pulsação. |
| Árvore de habilidades | As linhas não atravessam os ícones. Mouse e teclado permitem consultar os detalhes sem adicionar texto permanente aos nós. |
| Pausa | Ao pausar, o primeiro elemento do menu é Retomar. Os quatro comandos aparecem sem cabeçalho nem estatísticas. |
| Grade | Uma nave ou barreira ocupa as células correspondentes ao seu tamanho e à sua orientação. O jogador pode mudar sua rotação ao reposicioná-la. |
| Patrulha de naves | Selecionar uma nave exibe o contorno branco. Reposicionar e girar a nave desloca e gira o mesmo retângulo. A seleção de sentido inverte as setas e a proa sem deslocar o centro da nave. As três alças ajustam o retângulo em passos de uma célula. Um ajuste bloqueado restaura as dimensões anteriores. |
| Prioridade de patrulha | Ao confirmar uma segunda rota que compartilha uma célula com uma rota já confirmada, a primeira nave mantém sua patrulha e a segunda fica estacionária. Ao carregar um layout antigo com sobreposição, prevalece a primeira nave na ordem do layout. |
| Slots e orientação | A torreta só pode ser colocada em um slot. Após a colocação, o cone permite escolher sua direção. |
| Início da onda | A onda começa após a ação **Start Wave**. |
| Torreta simples | Um projétil que acerta um inimigo aplica 1 de dano antes de upgrades. |
| Torreta laser | O feixe vermelho permanece ativo por 5 s e entra em recarga por 10 s. Se o primeiro inimigo em sua trajetória for destruído durante a ativação, o feixe avança pela mesma linha. |
| Torreta de bombas | O contato com um inimigo antes de 3 s do disparo deixa a bomba sem detonar. Depois de armada, o contato provoca uma explosão em área. |
| Resultado e progressão | Sobreviver até o fim da onda concede a vitória e apresenta o bônus da missão. A derrota do fluxo inicial apresenta os abates antes da árvore. O jogador pode fazer upgrades e voltar à seleção de missões. |

## 8. Decisões de design em aberto

| Sistema                    | Decisões pendentes                                                                                                                                                                                |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Primeira derrota           | Especificar se o fluxo especial vale para a primeira partida ou para a primeira derrota. Definir resultado e destino nas derrotas seguintes.                                                      |
| Missões e ondas            | Definir quantidade e ordem das ondas, composição das hordas e intervalo entre ondas.                                                                              |
| Inimigos e objetivo        | Definir os arquétipos, como se movem, o que atacam e como barreiras e naves afetam seu avanço.                                                                                                    |
| Posicionamento             | Definir dimensões de grade e peças, rotações válidas, regras para células ocupadas, custos e disponibilidade de alterações durante ondas.                                                         |
| Balanceamento das torretas | Definir alcance, abertura do cone, cadência e prioridade de alvos. Especificar como se aplicam os 10 de dano do laser e a velocidade, o tempo de vida, o raio e o dano das bombas.                |
| Economia e progressão      | Medir a duração dos ciclos e a renda após as compras para recalibrar os custos dos upgrades. |

Documento de origem [VeathTec_GDD.md](VeathTec_GDD.md).
