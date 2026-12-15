# Crown Thief — O Ladrão de Coroas

RTS medieval de fantasia em 3D, desenvolvido em Godot 4.6+ e GDScript.

## Limpeza visual — 0.1.79

O Crown Thief deixa de carregar os modelos Blender herdados de unidades e edificios. A colecao antiga, seus metadados de importacao, backups e geradores dedicados foram removidos da arvore atual. A arte Kenney Castle e Kenney Survival continua integrada. Os perfis KayKit continuam preparados, mas os pacotes ainda nao estao incorporados; enquanto faltarem modelos, a geometria procedural e apenas uma representacao provisoria para testar as mecanicas, nao a arte final.

Os marcos de mapa, bandeiras, texturas, interface, audio, regras, faccoes e mapas ainda em uso permanecem ate sua substituicao. Creditos e licencas foram preservados. O historico abaixo documenta etapas anteriores, nao a lista atual de recursos.

## Arquitetura modular — 0.1.80

Os oito povos utilizam as fortificacoes Kenney Castle, com variacoes do telhado central e os marcadores de identidade existentes. As seis funcoes de producao (fazenda, mina, quartel, campo de arqueiros, estabulo e oficina de cerco) possuem composicoes distintas feitas com modelos do Castle Kit e Survival Kit. Os modelos medievais selecionados de KayKit, quando instalados, continuam tendo prioridade para os produtores compativeis. As composicoes preservam a fundacao, os limites de escala e a simulacao originais; nao adicionam recursos nem colisores. Ainda sao uma etapa de transicao artistica e nao foram aprovadas visualmente em partida. O pacote de personagens continua pendente.

## Origem

Recuperação da revisão 3D exata que serviu de base ao projeto Dead-Harvest-2 antes da adaptação visual 2D.

- Snapshot: [Dead-Harvest-2 / 07a01d3](https://github.com/SrTristeSad/Dead-Harvest-2/commit/07a01d32817ee7e32a21a86a9a8ec9cca7e15148).
- Projeto original: [Banners of the Eight](https://github.com/base-games/banners-of-the-eight), revisão 6d8e8b4b3d0f7923a950fa81b7c7c4443dec9b78.
- Copyright original (c) 2026 Flakerim Ismani. Licença MIT preservada em LICENSE; documentação original em UPSTREAM_README.md.

## Executar

Abra project.godot no Godot 4.6+ e execute o projeto. A cena original do jogo é Node3D.

## Estado

A recuperação preserva scripts, cenas, mapas e recursos originais. Os adaptadores e a automação da migração 2D não fazem parte desta nova linha. Os pacotes KayKit e Kenney ainda precisam ser integrados e testados. Não há garantia de compilação ou compatibilidade gráfica até a validação no motor.

## Arte 3D — 0.1.1

O pacote complementar Crown_Thief_Art_0.1.1.zip foi preparado a partir dos oito pacotes CC0 enviados por Alex. Extraia na raiz do projeto (ao lado de project.godot), depois abra o Godot para importar os recursos. O pacote contém os avisos de licença originais e um manifesto SHA-256. Os arquivos binários não estão incorporados neste commit.

O adaptador scripts/data/crown_art.gd prefere a arquitetura KayKit para castelo, quartel, campo de arqueiros, mina, torre e plantação em Dardanor, Mirgath, Verdant e Sahanar. As outras quatro facções e o estábulo preservam a aparência original nesta etapa. O ajuste uniforme de escala mantém os modelos dentro da área de construção e sobre a fundação; as colisões e navegação originais permanecem inalteradas. Sem a arte instalada, o jogo usa os modelos originais.

Os dez personagens do pacote contêm dez clipes originais incorporados a cada malha (incluindo idle, caminhada, corrida e morte). Eles ainda não substituem as unidades em partida: faltam validar a montagem das armas, as orientações e as animações específicas de ataque. Os outros modelos Kenney e KayKit estão preparados para a próxima etapa, não ligados a mecânicas novas.

A validação automática está em .github/workflows/validate-crown-thief.yml.

## Personagens e equipamentos — 0.1.2

Seis unidades receberam perfis visuais opcionais: Mason (Rogue + martelo Kenney), Footguard (Knight + espada e escudo), Longbow Marshal (Ranger + arco), Pit Reaver (Barbarian + machado), Thornblade (Rogue Hooded + espada) e Husk Bearer (Skeleton Warrior + lâmina e escudo). As associações são visuais: os IDs, atributos, facções e comportamento continuam originais.

O mesmo pacote Crown_Thief_Art_0.1.1.zip é compatível; não é necessário baixá-lo novamente. Extraia ao lado de project.godot e deixe o Godot importar os recursos. Se uma malha, animação de locomoção, arma ou osso necessário estiver ausente, o jogo recorre integralmente ao modelo anterior, sem deixar a unidade desarmada. Cavalaria, heróis e especialistas ainda não mapeados permanecem originais.

Os modelos usam os clipes Idle_A, Walking_A e, para o Mason, Use_Item (ou Interact) do pacote. As armas acompanham os ossos handslot.r e handslot.l via BoneAttachment3D. O ataque recebe apenas um breve deslocamento cosmético do modelo, não uma animação completa de espada/arco; o pacote FREE não fornece os golpes dedicados. Death_A está disponível no arquivo, mas ainda não há apresentação de cadáver animado ligada à morte.

O teste scenes/tests/crown_units_probe.tscn valida as associações, os aliases, a escala, os encaixes e os fallbacks, além de testar a importação real quando a arte estiver instalada. As poses dos equipamentos precisam de inspeção visual em partida.

## Natureza e mapas — 0.1.3

O adaptador de cenário escolhe modelos de árvores, pinheiros, rochas e tufos de grama de acordo com o clima e a posição, sem consumir a aleatoriedade da simulação. Há opções específicas de pinheiros nevados e rochas de areia. A escala é uniforme, limitada às dimensões visuais originais, e a base do modelo fica no chão. Os modelos importados precisam ser puramente visuais; cenas que contenham colisões, scripts ou obstáculos de navegação são rejeitadas.

As árvores normais e replantadas preservam grupos, metadados, obstáculos e colisores existentes. As rochas e os pinheiros preservam a navegação original; a vegetação rasteira é decorativa. Palmeiras, árvores mortas, cactos, líquidos, terreno e economia continuam com a implementação original nesta etapa.

A arte completa continua no Crown_Thief_Art_0.1.1.zip. A automação import-kenney-survival.yml também tenta recuperar diretamente do autor o Survival Kit 2.0, conferindo o SHA-256 exato do arquivo enviado (c3586341b5932c87eb43d75d915434f47daed168b17ed36a03e8ca9977c7443e). Ela importa apenas GLB, textura e licença, não sobrescreve arquivos divergentes e executa a validação após o commit. Se a fonte não estiver acessível ou o hash não coincidir, use o ZIP local. Os outros sete pacotes ainda não são publicados automaticamente.

Novo teste: scenes/tests/crown_nature_probe.tscn.

## Iluminação e superfícies — 0.1.4

Os oito biomas têm luz direcional e preenchimento ambiente próprios. O terreno mantém as dimensões e a cor dos mapas originais, com variação suave e textura existente quando disponível. Corrigidos os aliases de textura e céu para glacier e lowland.

As manchas de solo recebem bordas suavizadas. Em quatro mapas, uma mancha existente foi explicitamente marcada como superfície visual: rio em Salt River Bend, margem costeira em Ulpian Capital e trilhas em Spine Pass e Idrisar Caravan. Os demais campos JSON, inclusive tamanho, posição, rotação, objetos e jogadores, permanecem iguais. Água e lava têm margens e ondulação cosmética dentro das dimensões originais; a neve usa a mesma transição de borda. Nenhuma superfície acrescenta obstáculo, altera velocidade, causa dano ou modifica a navegação. Não se trata de uma simulação de rios.

A importação Kenney anterior falhou com HTTP 403. A automação agora tenta também o arquivo publicado pelo próprio Kenney no OpenGameArt (https://opengameart.org/content/survival-kit), sempre exigindo o SHA-256 exato do ZIP enviado. Se as duas fontes falharem, nenhuma arte divergente é incorporada. Os outros pacotes continuam no ZIP complementar.

Novo teste: scenes/tests/crown_landscape_probe.tscn. A compilação e a validação headless não substituem a inspeção gráfica dos shaders e das paletas.

## Pátios e suprimentos — 0.1.5

A importação verificada do Kenney Survival Kit 2.0 foi efetivamente incorporada ao repositório (commit eada06e429bfa682c9e1042f7739732ea825f94f). Os 80 GLB, textura e licença estão disponíveis sem instalar o ZIP complementar.

Sete papéis de edifício possuem perfis de decoração: fortaleza, fazenda, mina, quartel, campo de arqueiros, estábulo e torre. Cada edifício pode receber até dois detalhes proporcionais — caixas, baús, baldes, tábuas, bancadas e barris Kenney já incorporados; sacos, carrinho de mão, flechas e outros modelos KayKit quando o ZIP complementar estiver instalado. Não se trata de novos estoques, produção de comida, recursos ou mecânicas de cerco. Não existe nova rota de transporte.

O algoritmo procura posições determinísticas dentro da fundação, rejeita cenas com colisores/scripts e evita interseção com as malhas existentes. Se não houver espaço, o detalhe é omitido. A arquitetura KayKit de quatro tipos produtivos reserva uma faixa frontal dentro da área original, sem alterar colisões. Os suprimentos ficam ocultos durante construção/upgrade e são recriados com a aparência do produtor. As oito facções continuam com seus IDs e regras originais.

Novo teste scenes/tests/crown_workyard_probe.tscn; a composição estética ainda precisa ser revisada numa partida com câmera e renderizador reais.

## Fortificações — 0.1.6

Dardanor recebe um protótipo arquitetônico modular usando o Kenney Castle Kit 2.0: castelo central, quatro torres de canto, muralhas e portão fechado. A torre defensiva existente recebe uma estrutura de pedra com balista visual montada sobre a plataforma. A balista gira para a direção do alvo no momento do disparo e usa o efeito cosmético de projétil já existente. A orientação visual das flechas foi corrigida para o eixo frontal da malha. O efeito não roda em headless ou quando os atores estão ocultos.

As peças não adicionam colisões, modificam dano ou alcance, nem abrem passagem no terreno. O portão pertence à aparência do castelo, não é um portão construível independente. O indicador das melhorias de torre permanece visível também nos modelos importados. As sete outras facções preservam a arquitetura anterior. Se faltar um módulo, usa-se integralmente o modelo anterior.

O catálogo de cerco carrega balista, catapulta, trabuco, aríete e torre de cerco, inclusive as versões demolidas. Apenas a balista está ligada à torre existente; os outros modelos ainda não são unidades treináveis.

A automação import-kenney-castle.yml usa o arquivo publicado pelo autor em https://opengameart.org/content/castle-kit, conferindo o SHA-256 exato do ZIP fornecido (921f3f73927bb23106cae34bc21d5ab4b033a9fc120475e96f714a406e3169df). Ela importa 76 GLB, textura e licença CC0 e executa a validação real dos recursos. O ZIP complementar continua compatível. Novo teste: scenes/tests/crown_fortifications_probe.tscn. As proporções e encaixes modulares ainda precisam de inspeção gráfica em partida.

## Muralhas e portões construíveis — 0.1.7

Quatro novas estruturas passivas disponíveis aos construtores das oito facções: wall e gate (eixo leste-oeste), wall_ns e gate_ns (eixo norte-sul). Medem 4 x 2 ou 2 x 4 metros, usam o encaixe de 1 metro na interface e podem ser posicionadas lado a lado. Valores iniciais de balanceamento: muralha 60 ouro / 500 HP / 6s; portão 100 ouro / 420 HP / 8s. Não atacam, não são torres e não contam para requisitos de torres. As construções são rejeitadas quando o local estiver ocupado no início da obra. A lista de construção agora tem rolagem.

O portão começa fechado. O proprietário pode abrir ou fechar pelo painel de seleção, usando o CommandBus. Aberto, todos os times podem passar pelo vão; não há abertura automática nem autorização por facção. Os dois pilares continuam físicos, e a grade de navegação libera apenas as células não reservadas por outros obstáculos. O fechamento é recusado se alguma unidade viva estiver na área do portão. O estado é salvo e incluído no checksum de sincronização. O portão continua selecionável quando aberto e não revela sua posição através da névoa.

Os modelos usam os GLB Kenney Castle Kit já incorporados, com alternativas procedurais. A grade AStar3D corrige a indexação dos mapas retangulares e usa reservas idempotentes por proprietário para os edifícios; liberar um edifício não libera uma célula ainda reservada por outro. O mapa e o editor usam IDs separados de orientação (não rotação de 90 graus). Nenhuma IA nova constrói muralhas automaticamente nesta etapa. Não há arraste de linhas de muralha, passagem seletiva por facção ou máquina de cerco treinável ainda.

Novo teste scenes/tests/crown_barriers_probe.tscn. As proporções, movimentação real de tropas e interface ainda precisam de teste visual e de partida.

## Oficina e máquinas de cerco — 0.1.8

A Siege Workshop é construível pelas oito facções: 400 ouro, 15s, 650 HP, área de 5 x 5. Cada oficina recruta duas unidades da própria facção, sem substituir o elenco original: catapulta (350 ouro, 18s, 220 HP, alcance 16m, intervalo de 4,5s) e aríete (280 ouro, 14s, 360 HP, alcance 1,5m, intervalo de 3s). São valores iniciais de balanceamento, antes dos modificadores de recrutamento originais de Mirgath e Granmar.

Catapultas causam 25 de dano base a tropas e 100 a construções, mais dano em até cinco tropas inimigas próximas (12% do dano calculado, raio 2,6m). Aríetes causam 90 de dano base a construções e recusam ataques a unidades. Ambos usam a fila e o controle de movimento existentes, com malha real do Kenney Castle Kit, alternativas procedurais e identificação de equipe. A física usa cápsula um pouco mais larga; não há nova simulação de rodas. Catapultas exibem uma pedra em arco, com dano instantâneo conforme o motor original; o recuo e destroços são cosméticos. Máquinas destruídas não geram cadáver reanimável.

A oficina está no menu do construtor; ao selecioná-la, aparecem os dois botões de recrutamento. As unidades têm IDs por facção e usam a serialização existente. A IA original ainda não constrói oficinas nem planeja ataques de cerco especificamente. Não há trabuco, torre de cerco ou balista móvel treináveis nesta etapa. O teste scenes/tests/crown_siege_probe.tscn verifica catálogo, desbloqueio, fila, custos, dano, alvos e efeito de arco. A orientação visual, o tamanho dos veículos e a fluidez de passagem em portões precisam de teste gráfico.

## IA de cerco — 0.1.9

A IA adapta seu recrutamento quando identifica pelo menos duas muralhas, ou um portão fechado, nas proximidades da fortaleza inimiga (48m). A oficina só é priorizada depois de dois produtores econômicos concluídos, um quartel ou campo de arqueiros concluído e 75/90/120 segundos (difícil/normal/fácil). Limites simultâneos de máquinas vivas e em fila: fácil 1 catapulta; normal 1 catapulta e 1 aríete; difícil 2 catapultas e 1 aríete. Não há recrutamento ilimitado nem alteração dos perfis originais das oito facções.

Nas ondas já existentes, uma heurística procura muralhas e portões fechados próximos do corredor direto até o castelo inimigo. Máquinas recebem ordem explícita para atacar a defesa escolhida, soldados escoltam com ataque-movimento, e a IA redireciona o grupo quando o portão abre ou a defesa desaparece. Portões abertos e obstáculos afastados do corredor não são alvos dessa heurística. Isso não é um solucionador completo de cercos, não identifica todas as rotas alternativas e usa o conhecimento global de edifícios que a IA já tinha. A IA ainda não ergue muralhas próprias.

Corrigida a cobrança dupla na construção por IA: o custo agora é descontado apenas pelo trabalhador ao iniciar a obra (ou na implantação instantânea existente). Ordens pendentes entram na contagem e reservam orçamento para impedir duplicação e gastos concorrentes. O posicionamento verifica limites e locais já reservados; sem espaço válido não emite ordem. A oficina também valida ocupação ao iniciar a obra. Corrigido o alvo das ondas para usar a equipe inimiga, inclusive em IA contra IA e quando a fortaleza está na origem do mapa.

Novo teste scenes/tests/crown_siege_ai_probe.tscn. O teste headless cobre decisões, fila e produção, pagamento e reorientação dos alvos, não uma partida completa. A duração de ondas e eficácia contra fortalezas complexas precisam de simulação prolongada e inspeção em jogo.

## Defesa territorial da IA — 0.1.10

A IA pode construir uma linha frontal limitada, orientada pelo eixo dominante entre as duas fortalezas, com portão central e muralhas laterais de quatro metros. Fácil e normal usam até três segmentos (12m); difícil usa até cinco (20m). Os limites são por equipe e incluem obras pendentes. A implantação começa somente depois de 240/180/150 segundos (fácil/normal/difícil), três produtores econômicos concluídos, uma torre e um quartel ou campo de arqueiros. Mantém uma reserva adicional de 200/180/150 ouro na decisão de despacho. São parâmetros iniciais de balanceamento. A resposta de cerco da versão anterior conserva prioridade.

A busca considera limites do mapa, edificações existentes, ordens pendentes e células internas bloqueadas. As duas extremidades precisam de espaço local livre; a linha não fecha um perímetro completo. A construção é feita pelos trabalhadores reais, um segmento por vez, com os custos da versão 0.1.7. O plano reserva espaço contra novos edifícios comuns e pode ser recuperado pela correspondência com os segmentos existentes. Sem posição válida ou orçamento, a IA mantém o desenvolvimento original.

Portões de equipes IA ficam abertos quando não há ameaças nas proximidades, tentam fechar quando uma unidade inimiga capaz de atacar chega a 10m e reabrem quando a ameaça se afasta a 15m. A diferença de distância evita oscilações. O contrato anterior impede fechamento com unidades na passagem. Portões de jogadores humanos continuam exclusivamente manuais. A abertura não concede acesso exclusivo à facção proprietária.

Novo teste scenes/tests/crown_defense_ai_probe.tscn: planejamento, custo, montagem real de três segmentos, obstáculos, limite, abertura/fechamento e preservação das defesas vizinhas. A IA usa conhecimento global de tropas e edifícios, não reconhecimento por névoa. Não há cerco completo, guarnição de portão, previsão de invasões nem garantia de rotas em mapas complexos; os testes prolongados de movimentação e balanceamento ainda são necessários.

## Patrulhas e guarnições móveis — 0.1.11

A IA reserva soldados convencionais para patrulhar a entrada e as áreas econômicas da base, sem criar novas unidades, gastar recursos extras ou retirar heróis, construtores e máquinas de cerco das respectivas funções. Fácil, normal e difícil reservam no máximo 1, 2 e 3 soldados. Em paz a reserva é limitada a um quarto da tropa convencional e apenas ao excedente por arquétipo necessário à próxima onda original. Sob ameaça pode usar até um terço, com pelo menos um quando existem dois ou mais soldados, dentro do limite da dificuldade. Só novos soldados locais ociosos são destacados, sem recolher a onda de ataque já em movimento.

Os postos priorizam portões, depois fazendas e minas mais expostas e por fim a fortaleza. A patrulha usa destinos no lado interno da estrutura, validados pela grade e pelo caminho disponível. Alterna pontos sem repetir ordens em cada tick; reavalia o caminho após oito segundos. A guarnição intercepta tropas hostis capazes de atacar até 12m dos ativos protegidos, dentro de 42m da fortaleza, e retorna a um posto se a ameaça sair dessa zona. As verificações ocorrem no ciclo de decisão de 1,5s existente, não em cada quadro. As unidades continuam usando combate, deslocamento e colisão originais.

As guarnições não contam para a composição mínima das ondas e não recebem ordens de ataque estratégico ou retargeting de cerco. A atribuição é reconstruída pelo controlador e não opera equipes humanas. Novo teste scenes/tests/crown_guard_ai_probe.tscn verifica escolha, rotas, prioridades, preservação da onda, retorno e remoção de referências inválidas. Os números são parâmetros iniciais. Não há ocupação física de torres, escalação de turnos, defesa autônoma de todas as estruturas ou percepção limitada pela névoa; falta teste prolongado de movimentação e balanceamento em partida.

## Formações militares da IA — 0.1.12

Ondas ofensivas mistas com pelo menos quatro combatentes locais ociosos, incluindo uma linha de frente, podem reunir até 24 unidades em posições individuais. Infantaria e heróis ocupam a frente, aríetes seguem atrás, arqueiros ficam na retaguarda intermediária, catapultas atrás da linha de tiro e cavalaria nas duas laterais. O algoritmo orienta a formação em direção ao objetivo, com espaçamento de 2,4m e intervalos de 2,8m entre fileiras, ajusta os destinos à grade e verifica caminhos válidos para cada unidade. Construtores, guarnições, invocações temporárias e unidades já envolvidas em combate não entram na formação.

A formação tem dois estágios: reunião local e avanço até uma área de aproximação, antes de liberar as ordens de combate originais. Na reunião cada unidade anda no próprio ritmo; no avanço há um limite temporário de velocidade igual à velocidade do membro móvel mais lento, sem alterar atributos ou efeitos de status. O contato com inimigos, destinos bloqueados, perdas ou expiração do prazo encerram a formação. Uma unidade em combate não tem seu alvo substituído para satisfazer a formação; as máquinas de cerco recebem a estrutura escolhida pelo planejador. Mudança do alvo de brecha também libera os limites temporários. Se não houver espaço ou caminhos válidos, a onda usa o comportamento anterior.

Os limites, distâncias e prazos são escolhas iniciais. Não há formação rígida em cada quadro, marcha sincronizada por animação, garantia de escolta contínua em corredores estreitos, comando manual de formação ou nova regra de dano. O planejamento é heurístico, não uma simulação completa de batalha. Novo teste scenes/tests/crown_formation_ai_probe.tscn cobre a atribuição, destinos, velocidades, contato, exclusões e prazo. Os testes headless verificam ordens e transições, não a aparência nem a fluidez em uma partida longa.

## Combate coletivo da IA — 0.1.13

O controlador acompanha os soldados convencionais das ondas ofensivas e distribui alvos locais entre infantaria, arqueiros e cavalaria. A estimativa de dano usa o bônus original entre arquétipos, incluindo a exceção Pirust e imunidade a contra-ataques, sem aplicar dano nem alterar atributos. O cálculo considera distância, tempo para entrar no alcance, alvo atual, vida restante e estimativas de um próximo golpe de cada aliado já direcionado ao alvo. Concentra fogo suficiente para abater um inimigo e penaliza ataques excedentes se há outro alvo adequado. A estimativa não inclui todos os buffs, efeitos de assinatura, esquivas ou resistência do defensor; não promete um dano exato.

Quando há mais do dobro de inimigos combatentes na região de 12m, o custo de deslocamento ganha peso maior, favorecendo o combate próximo em vez de perseguições longas por uma vantagem de arquétipo. Não é uma retirada automática. Os soldados que terminam um confronto retomam a brecha ou o castelo adversário; perseguições sem outro alvo local são limitadas a 22m na reavaliação. Formação em andamento, guardas, heróis, construtores e máquinas de cerco não recebem novas ordens desse sistema. Máquinas mantêm o objetivo estrutural e a guarnição continua independente.

As consultas locais usam células espaciais de 12m, raio de busca entre 10 e 18m, e rodízio de até 48 soldados por ciclo de decisão existente (1,5s). Não há consulta de caminho AStar para cada par de combatentes. O sistema usa o conhecimento global existente da IA, não reconhecimento pela névoa. Os valores são parâmetros iniciais e o limite de ordens não é uma garantia de FPS. Novo teste scenes/tests/crown_battle_ai_probe.tscn cobre vantagens, distribuição, reserva de ataques externos, pressão local, retomada de objetivo, exclusões e referências removidas. A eficácia em batalhas longas, mapas complexos e grandes exércitos ainda precisa de simulação e teste visual.

## Retirada estratégica e reforços — 0.1.14

Soldados convencionais de ondas ofensivas podem recuar quando estão com até 30% da vida, a pelo menos 18m da fortaleza, em combate ou ataque-movimento e cercados por mais do dobro de inimigos combatentes em 12m (pelo menos dois inimigos). Fácil, normal e difícil permitem até 2, 4 e 6 retiradas simultâneas. O recuo usa o movimento existente, procura posições distintas e alcançáveis perto do castelo e verifica ausência de inimigos combatentes a 12m do ponto. Sem posição segura não há ordem de retirada. Um limite de 42s para o deslocamento evita ordens permanentes; após chegar, o soldado reúne-se por 10s se o posto permanecer seguro (limite de 24s), depois retoma o objetivo. Se perder a segurança ou o caminho, reavalia a posição em intervalos de 6s; se não houver alternativa ou o prazo expirar, volta às regras normais de combate. Não recebe cura, invulnerabilidade ou teletransporte. O mesmo soldado só pode iniciar nova retirada após recuperar pelo menos 55% da vida pelos sistemas existentes.

Ordens de onda, reorientação de brecha, patrulhas e seleção tática não interrompem uma retirada. Se houver perdas de pelo menos dois soldados ou retirada em andamento e pelo menos dois combatentes ainda na frente, o controlador pode enviar reforços existentes e ociosos, com pelo menos 60% de vida, perto do castelo, desde que não haja ameaça próxima à fortaleza. Fácil destaca até um; normal até dois; difícil até três (normal/difícil exigem pelo menos dois disponíveis). O intervalo entre reforços é de 12s. Usam ataque-movimento para juntar-se a um sobrevivente alcançável e continuam a ofensiva pelos sistemas existentes. Não gera soldados nem substitui a fila de recrutamento. Construtores, heróis, guarnições, máquinas e humanos não são controlados por essa doutrina.

O controlador usa consultas espaciais do combate coletivo e no máximo 48 candidatos à retirada por ciclo. A reserva e os prazos são parâmetros iniciais de balanceamento. Não existe moral global, retirada em massa ou garantia de fuga em terreno complexo; a fuga não imuniza contra dano. Novo teste scenes/tests/crown_recovery_ai_probe.tscn cobre retirada, posições, prioridade de ordens, reforços, retorno e referências removidas. Falta validar o movimento e a sobrevivência em partidas prolongadas.

## Economia adaptativa da IA — 0.1.15

A IA recruta dois trabalhadores no mínimo, com meta de capacidade econômica concluída, em construção ou pendente mais uma vaga para obras. Limites: fácil quatro, normal seis, difícil oito. Conta trabalhadores vivos e na fila. Seleciona fontes livres pela estimativa de ouro por segundo, considerando taxa original de coleta, capacidade de carga, velocidade e comprimento das rotas até a fortaleza. Fazendas e minas mantêm uma vaga e taxas de 5 e 10 ouro/s durante coleta; transporte e depósito continuam reais. Novas ordens de coleta e reparo da IA inicializam o caminho.

Preenche vagas produtivas antes de reparos ordinários. Um trabalhador por vez é designado à manutenção: castelo com até 75% da vida tem prioridade máxima, estruturas produtivas/defensivas com até 55% têm prioridade urgente. Dano pequeno (acima de 80%) não desvia trabalhador; reparo urgente pode deslocar coletor sem carga quando pelo menos dois estiverem produzindo. Prefere construtores ociosos ou coletores com menor carga.

Se perde todas as fontes, prioriza uma fazenda; após atingir duas vagas concluídas, tenta recuperar o mínimo de duas. Reserva 100 ouro quando não pode pagar a reposição, contabiliza ordens pendentes e usa pagamento normal. Mantém listas de construção originais e vantagem de dificuldade. A memória da capacidade máxima é local ao controlador. Não há novos recursos, esgotamento de minas nem renda artificial. Teste scenes/tests/crown_economy_ai_probe.tscn cobre recrutamento, estimativas, distribuição, manutenção e recuperação. Balanceamento e desempenho ainda precisam de partidas prolongadas.

## Painel econômico do jogador — 0.1.16

O botão ECO na barra de recursos abre um painel rolável da equipe local. Mostra saldo, quantidade de trabalhadores por atividade (ocioso, coleta/transporte, construção, reparo e outros), carga total em trânsito, vagas preenchidas, potencial nominal de coleta, filas individuais de treinamento e estado das construções. O indicador de ouro recebido usa amostras das estatísticas existentes em aproximadamente 10 segundos de tempo de partida, incluindo todas as entradas de ouro (não é lucro líquido nem somente mineração). Enquanto não há amostras suficientes indica Sampling. O potencial de coleta considera trabalhadores atribuídos, antes de transporte; os tempos de fila são trabalho base restante, não uma promessa de término em tempo real.

É possível selecionar todos os trabalhadores locais ociosos ou clicar em uma fazenda, mina, fortaleza ou produtor para inspecionar a construção no painel original. As linhas são atualizadas sem reconstruir botões existentes. Fechar com Esc, abrir tecnologia/ajuda/configurações, pausar ou terminar a partida fecha o painel; a abertura é bloqueada durante colocação/cast de poderes, pausa e tela de dessincronização. O painel não emite ordens de jogo nem altera custos, dados de facções, salvamento ou rede. O painel de seleção também atualiza a ocupação das fontes econômicas e a carga/atividade do trabalhador selecionado. A interface segue os textos em inglês e os estilos existentes.

Novo teste scenes/tests/crown_economy_hud_probe.tscn verifica relatório, amostras, seleção local, estabilidade de linhas e remoção de estruturas. O teste headless não confirma encaixe, legibilidade ou cliques físicos em resoluções reais; a inspeção visual ainda é necessária.

## Administração militar do jogador — 0.1.17

O botão ARMY abre um painel rolável com seleção das tropas locais por categoria: todos os combatentes, ociosos, infantaria, arqueiros, cavalaria, heróis e máquinas de cerco. Construtores e inimigos ficam fora dessas categorias. Os nove grupos de controle existentes podem ser gravados a partir da seleção atual e recuperados pela interface, sem modificar os atalhos originais. Os contadores excluem referências destruídas. A seleção e a escolha de formação permanecem locais e não geram unidades nem alteram a IA.

Quatro modos de deslocamento: Classic (original, padrão), Line (linhas de até doze), Column (duas colunas) e Mixed (infantaria/heróis na frente, aríetes atrás, arqueiros, catapultas e apoio atrás, cavalaria nos flancos). O modo é enviado como campo opcional dos comandos move e attack_move do CommandBus. O destino clicado orienta a formação em relação ao centro das tropas; posições individuais passam pela grade, verificação de espaçamento e caminho. Há busca limitada de âncoras alternativas. Se o conjunto não couber, exceder 64 unidades ou não tiver rotas, usa o deslocamento clássico. Não altera ataques diretos, atributos, formação de onda da IA, comandos antigos nem regras de dano. Não é uma formação rígida durante todo o percurso; unidades podem separar-se para combater. O modo é reiniciado para Classic ao criar o HUD de uma partida. A interface mantém o idioma e o estilo originais.

Corrigida também a estimativa da economia 0.1.15: agora compara pontos caminháveis dentro do alcance de coleta e depósito, evitando detours causados por centros bloqueados. O teste de perda de fontes identifica os trabalhadores realmente deslocados. Novo teste scenes/tests/crown_military_hud_probe.tscn cobre categorias, controles, grupos, destinos, serialização e ownership. Testes headless não confirmam o encaixe em todas as resoluções, sincronia LAN numa partida completa nem fluidez visual.

## Indicadores de ordens — 0.1.18

A visualização centralizada substitui as malhas de depuração de caminho que cada unidade criava. Exibe apenas ordens ativas dos atores locais selecionados, com até 32 ordens simultâneas e até 16 waypoints restantes por unidade. Uma malha de triângulos em lote, atualizada a cada 0,15s e nas alterações de seleção, desenha caminhos sólidos quando disponíveis, ligações tracejadas para intenções sem caminho apresentado, destinos individuais e uma bandeira para o ponto de reunião. Azul = movimento, laranja = ataque-movimento, vermelho = ataque, verde = coleta/depósito, ciano = reparo, dourado = construção, roxo = reunião. Alvos inimigos ocultos e unidades inimigas selecionadas não são exibidos; a visualização não consulta novas rotas nem altera a simulação. O painel ARMY permite desligar os indicadores persistentes. O castelo também pode receber um ponto de reunião pelo botão direito, assim como os produtores; o comando rejeita alvos de outra equipe.

Os efeitos transitórios de confirmação agora são disparados pelo evento command_applied do CommandBus, somente após aplicação bem-sucedida à equipe local; ordens rejeitadas ou ainda aguardando lockstep não geram confirmação. Os efeitos de coleta, reparo, construção e reunião passam a usar as mesmas cores. Não há uma malha por waypoint nem nós de colisão adicionais. Novo teste scenes/tests/crown_order_indicators_probe.tscn cobre estados, seleção, ocultação, limites, toggle, reunião e feedback. A aparência e a leitura em campo ainda requerem validação gráfica; o limite de 32 ordens é de visualização, não de seleção ou formação.

## Navegação e congestionamento — 0.1.19

Rotas em terreno livre dispensam AStar quando a linha direta é caminhável. As demais reutilizam até 384 rotas de grade, incluindo buscas sem solução, com cópias independentes para os chamadores. A cache é invalidada quando uma célula realmente muda de estado ou a grade é reconstruída; reservas sobrepostas que não alteram a caminhabilidade não invalidam as rotas. A escolha de uma célula de origem/destino livre usa acesso direto à grade sempre que possível. Métricas locais registram consultas, caminhos diretos, acertos na cache e buscas AStar. O contrato original de aproximação a centros de construções permanece para interações, mas ordens de movimento/ataque-movimento terminam em células caminháveis.

Unidades que não encontram caminho mantêm a ordem e aguardam, com nova tentativa a cada segundo ou quando o mapa muda. Não avançam diretamente contra obstáculos enquanto a grade existe. Caminhos ativos são revalidados quando a caminhabilidade muda. A recuperação de travamento espaça novas tentativas progressivamente (0,75 a 3s); em movimento/ataque-movimento, após travamentos repetidos, pode tentar um pequeno desvio lateral validado pela grade, preservando o destino. Aproximação final desacelera e a troca de waypoint verifica cantos bloqueados. Coleta, reparo, construção e aproximação de combate também reavaliam travamentos. Ordens de coleta/reparo inicializam o caminho no próprio trabalhador. RVO, colisões, velocidades-base, regras de ataque e facções foram preservados.

Novo teste scenes/tests/crown_navigation_probe.tscn mede cache, invalidação, rota interrompida, espera, retomada, desvio e 64 consultas idênticas. Esse teste é sintético e não representa uma batalha com 64 agentes em movimento. Não há garantia de FPS, ausência de todos os deadlocks, roteamento cooperativo de multidão ou passagem simultânea em gargalos. Os intervalos e distâncias são parâmetros iniciais; partidas longas e medições em hardware real continuam necessárias.

## Apresentação adaptativa — 0.1.20

A opção Adaptive visuals, disponível nas configurações do menu e da partida e salva em settings.cfg, é ligada por padrão. A distância tridimensional à câmera e a posição na área visível (com margem de 128 pixels) escolhem níveis de apresentação: próxima mantém o callback original de animação; intermediária amostra os clips até 15 vezes/s; distante até 8 vezes/s e remove sombras dos modelos; fora da tela suspende a avaliação das animações. Limiares iniciais de 46m e 82m, com histerese de 5m. Unidades selecionadas e visíveis mantêm a qualidade completa. O sistema reavalia a cada 0,25s. Modelos não são removidos nem substituídos; não altera colisão, navegação, vida, dano, cadência de ataques, produção ou estado determinístico. O retorno à proximidade restaura os modos originais de animação e sombra. A opção desligada restaura a apresentação original para unidades visíveis, mantendo a proteção contra efeitos headless e os limites de efeitos ativos.

Um controlador por mapa percorre até 48 objetos naturais por atualização de 0,25s (árvores, inclusive regeneradas, pedras, arbustos, palmeiras, pinheiros, cactos). Altera apenas o cast_shadow das malhas existentes, preservando o estado inicial de cada material/mesh e todos os obstáculos. Rastros apenas no nível próximo; flechas, flashes, pedras de cerco e destroços nos níveis próximo/intermediário; impactos e conclusão de obra/poderes podem aparecer no nível distante. Flechas/pedras suprimidas tentam um impacto simples. Limites de efeitos ativos por tipo: 64 rastros, 96 impactos, 48 flechas, 40 flashes, 24 pedras, 16 destroços, 16 pares de conclusão e 24 poderes. Efeitos são cosméticos, liberados pelos tweens/temporizadores originais, sem sombras; a indicação de comando do jogador não é reduzida. Headless não cria esses efeitos. Ataques e conclusão de obra ocultos não emitem os efeitos correspondentes a partir da origem escondida.

Teste scenes/tests/crown_visual_budget_probe.tscn cobre regras de níveis, troca de avaliação de animação, restauração de sombra, configuração, preservação de dados da unidade e ausência de efeitos headless. Não há ainda troca geométrica de malhas, redução do número de ossos nem medição gráfica de FPS. Os limites são parâmetros iniciais, e a aparência real, transições de zoom e consumo GPU/CPU devem ser avaliados em uma partida com renderização.

## Configurações gráficas — 0.1.21

Os menus principal e de pausa compartilham controles gráficos editáveis, com Aplicar e persistência no arquivo de preferências existente. Quatro perfis iniciais: Native (100% da resolução 3D, sombras altas, AA desligado; padrão), Performance (60%, sombras baixas, AA desligado), Balanced (80%, sombras médias, FXAA) e Quality (100%, sombras altas, MSAA 4x). A opção Custom é identificada automaticamente quando os valores não coincidem com um perfil. A escala 3D pode ser alterada de 50% a 100%, em passos de 10%; a interface mantém resolução e escala de canvas. Sombras desligadas/baixas/médias/altas usam a luz direcional do mapa; baixo = um mapa de sombra e distância 48m, médio = duas divisões e 80m, alto = quatro divisões e 100m. O ajuste de AA oferece Off, FXAA, MSAA 2x e MSAA 4x, sem combinar os métodos. A opção Adaptive visuals permanece independente. Não há troca de backend de renderização, seleção de GPU, upscaling temporal ou mudança de resolução da janela.

Os valores são validados antes do uso, e arquivos antigos recebem os padrões nativos. A luz de mundos recém-criados recebe as preferências, e a mudança em partida atualiza as luzes registradas. Cor, energia e ambiente de cada bioma são preservados. O menu principal e o menu em partida passam a ter áreas roláveis para comportar as opções extras. Os controles editam uma cópia local até Aplicar; não entram no estado determinístico da partida.

Teste scenes/tests/crown_graphics_settings_probe.tscn verifica perfis, limites, propriedades do viewport, sombras, mapa, migração/persistência e controles reais dos dois menus. Valores são parâmetros iniciais. O teste headless não comprova FPS, qualidade de sombras ou antisserrilhamento em GPU real, nem a aparência dos menus. A escala é bilinear; 60% corresponde teoricamente a 36% dos pixels de renderização 3D nativa, não a 64% de redução de custo total nem a uma promessa de FPS.

## Monitor de desempenho — 0.1.22

F10 mostra/oculta o monitor local durante uma partida; também existe Performance monitor nas configurações gráficas de ambos os menus. Desligado por padrão. F10 altera a preferência da sessão imediatamente, e Aplicar nas configurações persiste a preferência junto às demais. O painel é não modal e não bloqueia cliques no mapa, exceto no botão Copy report, que copia somente o relatório exibido para a área de transferência local. Não há telemetria enviada automaticamente nem registro em disco de partidas. O painel atualiza a cada aproximadamente 0,5s quando visível e não amostra nada quando oculto. F10 não altera um rascunho de configurações aberto.

Mostra FPS do motor, tempo de quadro aproximado por 1000/FPS, média/mínimo/máximo de até 20 amostras recentes (não são percentis de frame time nem 1% low), tempo de processamento e física, memória estática rastreada pelo motor e seu pico, memória de vídeo reportada quando disponível, draw calls/objetos/primitivas renderizados, nós e recursos, tamanho do viewport lógico e escala 3D. Tempo de processamento não equivale a tempo exclusivo de GPU, memória estática não equivale a todo o RAM do processo, e ausência de métrica de vídeo não significa uso zero. Headless apresenta N/A nas métricas gráficas. A contagem de unidades, trabalhadores, combatentes, construções, filas e ordens aguardando rota é somente da equipe local. Métricas globais do motor e navegação são agregadas, sem posições ou identificação de adversários.

As taxas de navegação usam diferenças de contadores e tempo monotônico real entre amostras, sem fazer novas buscas de caminho. A geração (epoch) dos contadores é incrementada a cada reset, evitando taxas espúrias quando a grade é reconstruída. A pausa é identificada no painel; as taxas são por segundo real, não por segundo de simulação. Não há alteração automática de qualidade nem leitura de métricas pela IA, pelo combate ou pelo lockstep.

Teste scenes/tests/crown_performance_monitor_probe.tscn cobre histórico limitado, taxas, resets, unidades locais, ausência de métricas gráficas headless, não mutação do estado de jogo, toggle, configuração em rascunho e persistência. O teste não mede ganho de FPS ou custo em GPU real. O novo painel ainda precisa de inspeção de legibilidade e posicionamento em resoluções reais.

## Benchmark local — 0.1.23

Abra Benchmark no menu principal, escolha 50, 100, 200 ou 400 unidades iniciais totais e um dos dois modos. March coloca dois grupos aliados de Dardanor para atravessar o mesmo campo em sentidos opostos sem adversários. Battle coloca metade Dardanor e metade Mirgath, com a proporção fixa de três soldados de infantaria, um arqueiro e um cavaleiro por cinco unidades, usando ataque-movimento real e permitindo baixas. Não há reposição artificial, invulnerabilidade, controlador econômico, condição de vitória, névoa ou automação da qualidade. O campo fixo de 144x96m usa o construtor de terreno, árvores, pedras, obstáculos, navegação e os modelos existentes (ou fallbacks se o pacote de arte opcional estiver ausente). A câmera é fixa para comparação; os perfis gráficos existentes são respeitados.

Criação incremental de até 20 unidades por frame, seguida de 3s de aquecimento com física e apresentação. A medição começa imediatamente antes de emitir as ordens e dura pelo menos 20s de relógio monotônico (até o próximo frame); o relatório separa tempo real e simulado, tempo de preparação, custo inicial das ordens, sobreviventes, chegadas e esperas de rota. Registra throughput médio de frames por segundo, p95/p99 e pior intervalo real entre frames, amostras agregadas dos monitores do motor e diferenças dos contadores de navegação. Os percentis usam até os primeiros 20000 intervalos; valores headless de renderização/FPS são indisponíveis. Inclui perfil gráfico, viewport, renderer, identificação de CPU/GPU, número de CPUs lógicas, modo VSync e limite de FPS. A amostra final considera somente intervalos completos, inclusive em abortos. Os tempos não representam uso exclusivo de GPU; memória é a reportada pelo motor, não RAM total.

Abort interrompe o teste e identifica o relatório parcial, se a medição já começou. New test recarrega a cena descartável para evitar resíduos de efeitos, unidades e rotas. Copy report copia o texto localmente. Não grava partidas, não modifica preferências, não envia telemetria. O modo de teste não representa uma partida completa com IA, bases, minimapa, névoa e economia. A contagem inicial de unidades não é mantida após mortes no modo Battle. O menu também passa a mostrar a versão real do projeto.

Teste scenes/tests/crown_benchmark_probe.tscn valida as oito combinações de layout, cálculos de intervalo, interface e uma simulação curta de 50 unidades reais em movimento. Não executa os quatro tamanhos com renderização em CI nem mede FPS de hardware. Use as mesmas configurações, tamanho da janela e pacote de arte para comparar resultados em sua máquina.

## Índice espacial de combate — 0.1.24

CombatIndex mantém células XZ de 8m, separadas pelos grupos de unidades e construções de cada equipe. A entrada/saída da árvore e notificações de transformação atualizam a associação; a movimentação física confirma a posição após move_and_slide. Alterações dentro da mesma célula não recriam listas. A consulta devolve candidatos em células que interceptam a caixa do raio; os chamadores preservam a distância 3D exata, a comparação estrita/inclusiva original, filtros de vida e de armas, prioridades e dano. Aquisição automática e torres usam candidatos sem ordenar todos; empates respeitam a ordem da árvore, incluindo prioridade de unidades sobre construções. Assistência de XP a heróis e danos de área comuns/limitados usam candidatos na ordem da árvore para preservar efeitos colaterais. A névoa local não altera a regra de combate existente. Não muda a distância de aquisição, intervalo de ataque, velocidade, status, IA de ondas ou atributos das facções.

Grupos pequenos (até oito membros), grupos com membros não indexados detectados pela contagem e consultas muito amplas usam a lista original; isso preserva compatibilidade e evita percorrer uma grade enorme. Objetos são registrados durante sua vida na árvore; reset da partida reinicia as métricas, não apaga registros de atores ainda presentes. A implementação considera centros dos atores e mapas estáticos como antes; não é uma nova colisão espacial ou teste de linha de visão. Não substitui as demais consultas globais de poderes de facção e IA.

O benchmark passa a registrar consultas, candidatos examinados, quantidade equivalente de candidatos da busca global, fallbacks e mudanças de célula durante o intervalo medido. As métricas não influenciam a simulação e ficam no relatório local do benchmark, sem detalhar posições de inimigos. Teste scenes/tests/crown_combat_index_probe.tscn compara a busca indexada com a original, verifica empates, mudança de hierarquia, teleporte, eixo vertical, morte, liberação de registros, armas de cerco, compatibilidade e cenário de 100 consultas repetidas. No cenário disperso, a expectativa é 300 candidatos contra 10000 da busca anterior; isso não é uma medida de FPS, nem representa o pior caso em que todos os inimigos estão concentrados na mesma área. O ganho real depende da distribuição, custo das atualizações e hardware.


## Validacao local e CI — 0.1.59

A mesma lista de 24 cenas de teste e usada pelo GitHub Actions e pelo executor local. O modo rapido (smoke) prioriza navegacao, indice espacial de combate e benchmark; o modo full inclui os testes de arte, IA, economia, HUD e apresentacao, incluindo o teste grafico da paisagem. Cada cena roda em um processo separado, com tempo limite, codigo de saida, marcador PASS e verificacao de erros de script/shader. Nao e um teste de FPS de hardware.

No Windows, abra um terminal na pasta do projeto. Requer Python 3 e Godot 4.6.2 (preferencialmente o executavel `_console.exe` da distribuicao do Godot). Blender pode ser necessario para a importacao dos modelos originais; configure-o no editor caso ainda nao esteja configurado.

```bat
VALIDAR.bat --godot "C:\Godot\Godot_v4.6.2-stable_win64_console.exe"
VALIDAR.bat --godot "C:\Godot\Godot_v4.6.2-stable_win64_console.exe" --suite full
```

O caminho acima e um exemplo: substitua pelo caminho real da sua instalacao. Caso Godot ja esteja no PATH, basta executar `VALIDAR.bat` ou `VALIDAR.bat --suite full`. Use `--skip-import` somente se a pasta .godot ja contiver os recursos importados da revisao em teste. Use `--keep-going` para coletar falhas dos outros testes mesmo quando um deles falhar. Feche o editor antes da validacao para evitar importacoes simultaneas.

No Linux, execute `python3 tools/validate_crown_thief.py --godot /caminho/godot --suite full`. O parametro `--software-graphics` e destinado a Linux com Xvfb/Mesa instalado.

Os arquivos de log e o summary.json ficam em `build/validation/run-*` (pasta ignorada pelo Git). A saida do programa e zero apenas quando todos os testes solicitados passam. A CI preserva os logs em um artefato quando o executor chega a iniciar a tarefa. Falhas antes da atribuicao de um executor continuam dependendo da infraestrutura, disponibilidade e limites da conta GitHub.

A CI cancela validacoes obsoletas na mesma branch, evitando que cada commit intermediario consuma um executor simultaneamente. A validacao de commits de importacao de arte explicitamente selecionados continua independente. Uma execucao cancelada nao conta como aprovada.


### Diagnostico isolado — 0.1.60

Para listar os testes disponiveis sem iniciar o Godot:

```bat
VALIDAR.bat --suite full --list
```

Para executar somente a navegacao ou selecionar varias cenas:

```bat
VALIDAR.bat --probe crown_navigation_probe
VALIDAR.bat --probe crown_navigation_probe --probe crown_combat_index_probe --keep-going
```

O executor exige um marcador PASS completo, codigo de saida zero e ausencia dos erros de script/shader monitorados. Um processo que excede seu limite de tempo tem sua arvore de subprocessos encerrada (grupo de processos no Linux; taskkill no Windows). O resumo JSON e atualizado atomicamente apos cada teste concluido; uma execucao interrompida permanece INCOMPLETE. O arquivo `tools/test_validate_crown_thief.py` exercita o executor independentemente do Godot, com subprocessos Python e resultados simulados para o agendamento das cenas:

```bat
py -3 tools\test_validate_crown_thief.py -v
```

Esses testes verificam somente a infraestrutura de validacao; nao substituem os testes de jogo. A CI roda essa verificacao antes de baixar Godot e instalar Blender.
