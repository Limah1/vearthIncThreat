# VearthIncThreat


## ---

## Game Overview


	O design do game gira em torno de misturar elementos de RTS com elementos de Tower defense, onde objetivo principal é fazer com que o jogador defenda a terra de hordas de inimnigos e diferentes e bizarras ameaças.


## Inspirações
	Sir we have an orc problem , pela proposta de ter milhoes de inimigos spawnando.
	 A versão incremental desse game que acabei matando no inicio do ano.
	 Star Trek e e jogos de lutas navais.



## Core Loops


	O principal core loop do game é:
		Selecionar missão, jogar, fazer upgrade, selecionar missão.
	 Dentro das missões será, posicionar os objetos do game, dar Start Wave, caso vença vai aparecer a tela de vitória como bonus de grana do nível e caso perca, vai aparecer a tela de quantidade de ameaças mortas e depois vai para skill tree. (Isso só vai ocorrer na primeira vez do jogador no game.)



## Preparação/Placement

	Nesse momento vamos ter um GRID definido por nível, cada barreira/nave  vai ter um tamnanho definido pelo GRID.
		Quero ter como referencia de UI a imagem ![[UIExample.jpg]]
	  ### Mecânica de barreiras/naves
		  O jogador vai clicar no icone da estrutura, decidir a sua rotação (deve aparecer aqui o ícone de rotação) e  posicionar no GRID, caso deseje reposicionar ele também poderá decidir a rotação
		
		## Mecânica de Torretas
			O jogador vai poder selecionar a torre e colocar nos slots do mapa, só é possivel colocar torres em slots, dpeois de posicionar deve aparecer o cone que já está no game para que o jogador escolha como posicionar a torre  
			 Elementos de UI - leia como a UI deste game está mostrando a vida das unidades do jogador, é aí que quero me inspirar (apenas as barras de vida)
		![[Objets.jpg]]


### Torretas

	Torreta simples - Vai atirar projéteis em um intervalo de tempo,projéteis vão causar 1 de dano, inicialmente.
	  Torreta laser - Teremos um laser que ficará ativo por 5 segundos e vai ter um tempo de recarga de 10s, o dano que vai causar será de 10, o feixe tem que ser vermelho, ele vai bater no primeiro inimigo, assim que matar vai contiuar sua extensão
	  Torreta de bombas - Vai disparar bombas que ao contato com inimigos irá explodir em área, as bombas serão disparadas com velocidade variavel que deve estar dentro do range da torre, elas vão ter uma "invencibilidade" de 3 segundos depois de disparadas e então poderão ser ativadas, quando um inimigo entrar em contato elas devem explodir.




Progressão