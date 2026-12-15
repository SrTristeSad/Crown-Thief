# Crown Thief — O Ladrão de Coroas

RTS medieval de fantasia em 3D, desenvolvido em Godot 4.6+ e GDScript.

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
