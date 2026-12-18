# Changelog

Todas as mudanças notáveis neste projeto serão documentadas neste arquivo.

O formato é baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.0.0/).

---

## [Não lançado] — SaaS multi-tenant para centrais de motofrete

### Deploy padronizado (2026-12-18)

**Na prática**
- Publicar uma versão nova passa a ser um comando só no servidor: `./scripts/deploy.sh`.
- O script faz backup antes de subir e só termina com sucesso quando o sistema responde. Se algo falhar, ele para e mostra o log.

**Técnico**
- `scripts/deploy.sh` reescrito para o Docker Compose (o antigo era do fluxo PM2): `git merge --ff-only origin/main`, `docker compose config`, `backup agora`, `up -d --build` e espera do `/api/health/ready`. Recusa rodar com alterações locais em arquivos versionados.
- `docs/OPERACAO_PILOTO.md` e a seção Deploy do `CLAUDE.md` apontam para o script.
- Ainda não foi executado no servidor: conferir no próximo deploy.

### Aviso ao destinatário pelo WhatsApp em um clique (2026-10-22)

**Na prática**
- No detalhe do pedido (central e empresa cliente), quando o pedido tem o telefone de quem recebe, aparece o botão verde **"Avisar: saiu para entrega"** ou **"Avisar: entregue"**, conforme a etapa.
- Um clique abre o WhatsApp já na conversa com o destinatário e a mensagem pronta, com o nome da central e o link de rastreio. Basta apertar enviar.
- Sem telefone, o botão continua abrindo o WhatsApp para escolher o contato.
- Não tem custo nem depende de provedor. O envio automático (sem clique) segue na issue #16.

**Técnico**
- `src/lib/whatsapp.ts`: `telefoneWhatsApp()` normaliza telefone brasileiro (fixo ou celular, com ou sem 55/0), `mensagemAviso()` monta o texto por etapa e `linkWhatsApp()` gera o `wa.me`. Coberto por `tests/whatsapp.test.ts`.
- `POST /api/pedidos/[id]/rastreio-publico` devolve também o nome da central (o de exibição só no plano Marca própria, igual ao rastreio).
- `CompartilharRastreio` abre a janela antes do `fetch` para o navegador não bloquear o pop-up.

### Evolução operacional (2026-10-22)

**Na prática**
- **Despacho mais confiável:** o motoboy só fica disponível depois que o GPS confirma onde ele está, e o sistema só oferece corrida para quem mandou posição nos últimos 2 minutos. A tela do motoboy avisa se o GPS falhar.
- **Agendamento no horário da central:** a data agendada é lida no fuso da central, não no do navegador de quem pede.
- **Repasse congelado:** cada corrida nova guarda o valor do motoboy na criação. Mudar o percentual depois não altera corridas antigas. As corridas antigas recebem um valor estimado e o fechamento avisa quantas são.
- **Ocorrências e histórico:** motoboy, cliente e central registram problemas no pedido (destinatário ausente, endereço errado etc.). A central resolve, e todo pedido tem uma linha do tempo.
- **Troca de motoboy** antes da coleta, com motivo registrado.
- **Painel de atrasos** no despacho: corridas paradas além do limite da central (coleta e entrega, configuráveis), ocorrências abertas e telefone de suporte.
- **Busca de pedidos** por código, cliente, destinatário, referência ou endereço.
- **Aviso de conexão** no topo quando a internet cai, e erros de rede visíveis no despacho e no fechamento.
- **Nova entrega:** nome e telefone de quem recebe, referência da venda, rascunho e "repetir esta entrega".
- **Acertos:** a central registra cada pagamento ao motoboy (com referência do comprovante); o motoboy vê o saldo a acertar.
- **Rastreio público:** horário real de chegada na coleta, aviso quando o GPS do motoboy está desatualizado e botão para ligar na central.
- **Landing:** exemplos por segmento e os 3 passos de ativação.
- **Pagamento online (inativo):** checkout pela conta da própria central (Stripe Connect). Só aparece quando a plataforma configurar as chaves; sem elas, nada muda para a central.

**Técnico**
- Migrations `202610220001_evolucao_operacional` (campos em `organization_settings`, `motoboys` e `pedidos`; tabelas `pedido_eventos`, `ocorrencias`, `acertos`) e `202610220002_stripe_connect` (`stripeAccountId`, `gateway_eventos`). Rodar `prisma migrate deploy` antes de subir o servidor novo.
- A migration preenche `valorRepasse` dos pedidos antigos com `repasseEstimado = true`; não toca em pagamentos, transações nem saldos.
- `src/lib/agendamento.ts` (`dataNoFuso`) converte o relógio local da central para UTC e recusa horários que não existem no fuso.
- `ofertarPedido` filtra `localizacaoEm` dos últimos 120 s; o ócio para o desempate vem de `disponivelDesde`.
- Rotas novas: `api/pedidos/[id]/operacao`, `api/operacao`, `api/acertos` (idempotente por `chave`), `api/organizacao/pagamentos`, `api/pagamentos/checkout` e `api/pagamentos/stripe/webhook` (assinado, idempotente por `gateway_eventos`, confere conta conectada × central × valor).
- Teste de isolamento cobre todas as rotas novas, incluindo webhook assinado de outra central.
- `src/lib/public-api.ts` libera `POST /api/pagamentos/stripe/webhook` no proxy, que antes respondia 401 ao provedor (PR #40).

### Transições entre telas (2026-10-11)

**Na prática**
- **Entrar no sistema:** depois do login, uma faixa colete (laranja com as faixas refletivas) atravessa a tela da esquerda para a direita. Atrás dela já aparece o painel.
- **Dentro do sistema**, cada troca de tela mostra para onde a pessoa foi:
  - abrir um detalhe (um pedido, por exemplo) desliza a tela para a esquerda, e voltar para a lista desliza para a direita;
  - no menu lateral do painel, descer no menu sobe a tela e subir no menu desce;
  - nas abas do motoboy e do cliente, o movimento é para o lado;
  - a tela nova chega e "freia", passando um pouco e assentando, como a moto parando na porta. O total fica abaixo de meio segundo.
- O destaque do item ativo desliza de um item para o outro, no menu lateral e nas abas.
- O menu lateral e o cabeçalho ficam parados; só o conteúdo troca.
- **Carregamento:**
  - a rota da marca se traça em laço no lugar do spinner e só aparece se a espera passar de 250 ms;
  - o conteúdo que chega depois sobe e assenta;
  - o cabeçalho do motoboy e do cliente não some mais enquanto a tela carrega.
- Quem pede menos movimento no sistema vê as trocas sem animação.
- O botão voltar do navegador troca a tela sem animação.

**Técnico**
- Usa o `<ViewTransition>` do React que o Next 16 embute no App Router. Os tipos vêm de `react/canary` (`src/types/react-canary.d.ts`).
- `src/lib/navegacao.ts`:
  - `areaDe()` e `direcaoNavegacao()` calculam a direção a partir da rota anterior e da nova;
  - o comportamento está coberto por `tests/navegacao.test.ts`.
- `src/components/layout/Transicao.tsx` tem dois níveis:
  - `TransicaoArea`, no layout raiz, com `key` igual à área e nome `area`;
  - `TransicaoTela`, com `key` igual à rota e nome `tela-<área>`, para que telas de áreas diferentes nunca formem par.
- O React só forma o par se a tela que sai também tiver classe diferente de `none`, por isso sempre existe uma classe base.
- O cabeçalho do motoboy e do cliente passou para os layouts dos grupos (`AppShell`) e saiu das 7 páginas.
- `FullPageLoader` virou `PageLoader` nessas páginas.
- A tela de entrega do motoboy usa `router.push` em vez de `window.location`.
- A cortina é só CSS:
  - o fundo do `::view-transition-image-pair(.area-entrar)` desenha a faixa;
  - `clip-path` sincronizado revela a tela nova e esconde a antiga;
  - a posição é animada com `@property`.

### Entrada da landing com mapa de cidade (2026-10-11)

**Na prática**
- O painel ao vivo do topo virou uma cidade de verdade, inspirada no centro de Juiz de Fora:
  - Av. Barão do Rio Branco, Av. Getúlio Vargas, Rua Halfeld, Parque Halfeld com árvores, Rio Paraibuna com pontes e o bairro São Mateus;
  - quadras com prédios, que aparecem do centro para fora quando a página abre;
  - outros motoboys online circulando pelas ruas.
- A corrida agora tem câmera:
  - abre mostrando a cidade inteira com o radar procurando motoboy;
  - aproxima na oferta e no aceite;
  - segue a moto pela rota com o tempo restante ao lado;
  - termina no destino com o carimbo de "Entregue".
- O título entra linha a linha e "Fecha o dia." ganha uma rota desenhada embaixo.
- Quem pede menos movimento no sistema vê o painel parado, no meio da entrega.

**Técnico**
- `src/components/landing/MapaCidade.tsx`:
  - mundo 760×480 visto por uma janela 380×240;
  - exporta `CidadeBase` (memo), `Frota`, `camera()` e as coordenadas da rota.
- Prédios e árvores usam um gerador pseudoaleatório só com aritmética inteira (mulberry32), com coordenadas arredondadas. O `Math.sin` dava valores diferentes entre Node e Chrome e quebrava a hidratação.
- `DespachoAoVivo.tsx`:
  - a moto e a câmera passaram a usar `requestAnimationFrame` + `getPointAtLength` (hook `usePercurso`);
  - o motivo: `animateMotion` conta o tempo desde a abertura do documento e, inserido depois, pulava direto para o fim.
- `globals.css`:
  - variáveis `--mapa-*` nos temas claro e escuro;
  - classes `.mapa-quadra`, `.mapa-camera`, `.radar` e `.linha-mascara`, com fallback para movimento reduzido.

### Identidade visual aplicada no site (2026-10-11)

**Na prática**
- O site inteiro segue a marca nova (`brand/README.md`):
  - papel e asfalto como base, laranja colete com intenção;
  - títulos em Archivo estreitado e rótulos em caixa alta;
  - códigos, horários e valores em IBM Plex Mono;
  - faixa colete, rota (anel, linha e ponto) e placa Mercosul.
- **Landing nova:**
  - painel de despacho **ao vivo** no topo, que roda uma corrida inteira em loop: oferta com contagem de 90 s, aceite, coleta, moto percorrendo as ruas e carimbo de "Entregue";
  - o grupo de WhatsApp sendo riscado e trocado por uma corrida organizada;
  - "Como funciona" com uma rota que se desenha conforme a página rola;
  - rastreio com uma chave que troca a marca do EPM pela da central;
  - fechamento com valores rodando como taxímetro.
- As animações vêm da operação (rota se desenhando, ponto de entrega pousando como carimbo, reflexo de farol na faixa colete, GPS pulsando, odômetro), e não de efeitos genéricos. Quem desativa movimento no sistema vê o estado final direto.
- **Telas de entrada** (login, criar central, convite) com painel asfalto, assinatura "Despacha. Rastreia. Fecha o dia." e rota animada.
- **Rastreio público** igual ao mockup da marca: mapa com a rota na cor da central, código do pedido, status em título grande, linha do tempo com horários e rodapé conforme o plano.
- **Painel e apps:**
  - faixa colete no topo;
  - item ativo do menu com marcador laranja;
  - títulos de página no estilo da marca;
  - valores em mono;
  - anel de contagem nas ofertas do motoboy.

**Técnico**
- `globals.css`:
  - tokens `--faixa`, `--rota`, `--asfalto`;
  - classes `titulo-display`, `cartaz` e `rotulo`, sem o prefixo `text-` para o tailwind-merge não apagá-las (`.text-display` fica como sinônimo);
  - `faixa-colete` com reflexo, `placa`;
  - animações `rota-traco`, `pouso`, `gps-pulso`, `chega`, `regua`, `carimbo` e `status-troca`, com fallback completo para `prefers-reduced-motion`;
  - o hero anima só com CSS (`.entrada`), sem depender do JavaScript.
- Componentes novos:
  - em `src/components/brand/`: `Faixa`, `Rota`, `Placa`, `Odometro`, `ContagemOferta` e `NaTela` (com `useNaTela`, `IntersectionObserver`);
  - em `src/components/landing/`: `DespachoAoVivo` (SVG com `animateMotion`, que acompanha qualquer largura), `AntesDepois`, `ComoFunciona` (progresso por rolagem com `requestAnimationFrame`), `RastreioMarca` e `FechamentoDemo`.
- Primitivos:
  - botões e campos com raio de 10 px e cartões com 16 px;
  - botão de ação com `--brand-fg`;
  - `PageHeader` e `CardTitle` no estilo da marca;
  - KPIs e fechamento em mono.
- O rastreio público ganhou `codigo` (6 últimos caracteres do pedido, nunca o id inteiro).
- Inclui os arquivos da identidade que estavam fora do git: `brand/`, ícones e OG em `public/`, `layout.tsx` (Archivo e IBM Plex Mono, metadados novos) e `Logo.tsx`.
- Verificado:
  - capturas em desktop e celular (emulação real de 390 px, sem rolagem horizontal), nos temas claro e escuro;
  - nenhum erro de console no build de produção em landing, login, registro, rastreio e login da central;
  - lint, tipos e 162 testes.

### Etapa 7 — Textos e documentação (2026-10-11)

**Na prática**
- A página inicial agora fala com o **dono da central**: "Sua central despachando, rastreando e fechando o dia num sistema só, com a sua marca, por preço fixo. Sem comissão por corrida."
- A página mostra:
  - as dores do WhatsApp;
  - como funciona em 3 passos;
  - os recursos;
  - os **planos com preço fixo**;
  - um FAQ de dono de central.
- A calculadora de preço para o consumidor final saiu. O botão principal virou "Criar minha central".
- O login e a tela lateral de entrada falam de central, e não mais de "solicitar entregas".
- One-pager e pitch foram reescritos para o modelo SaaS. Saíram os números de TAM/SAM sem fonte, a "taxa de 10–15% por corrida" e a afirmação de "código 100% proprietário", que ainda depende do acerto com o cliente original.

**Técnico**
- `src/app/page.tsx`: landing nova. Os planos vêm de `src/lib/planos.ts`, então preço e limite mudam num lugar só.
- `src/components/landing/PriceCalculator.tsx` foi removido (era usado só pela landing).
- `AuthLayout` e `login` com textos novos.
- `README.md`: modelo e papéis, funcionalidades, mapa de rotas, modelos, fórmula de preço da central, despacho, instalação (`create-admin` com `ORG_SLUG`, `CRON_SECRET`, seed) e roadmap.
- `docs/ONE_PAGER.md` e `docs/PITCH_INVESTIDORES.md` foram reescritos a partir de `docs/PLANO_NEGOCIO.md`, com fontes nos concorrentes.
- `docs/PLANO_EVOLUCAO.md`: aviso de reposicionamento no topo e seção 12 com a nova ordem (Etapas 0–6 ✅ → WhatsApp e domínio próprio → piloto → fase 2: Pix, Pedeli, ETA real, SSE).
- `docs/CORRECOES_OPERACIONAIS.md`: regra de aceite atualizada para o despacho com oferta.

### Etapa 6 — Despacho com oferta (2026-10-11)

**Na prática**
- Quando entra um pedido, o sistema oferece a corrida ao **melhor motoboy online**, pelo mesmo score de antes: proximidade da coleta, avaliação e tempo parado.
- No app, o motoboy vê a oferta com o **seu ganho**, os bairros, a distância e uma **contagem de 90 segundos** para aceitar ou recusar. O endereço completo só aparece depois do aceite.
- Se ele recusa ou o tempo acaba, a corrida vai para o próximo. Ninguém recebe duas ofertas ao mesmo tempo, e a mesma oferta nunca vira dois aceites.
- Depois de **3 tentativas**, ou se não houver ninguém online, o pedido cai na fila **"Sem motoboy"** em **Painel → Despacho**. O despachante vê um aviso no painel e pode atribuir na mão ou "ofertar de novo".
- O motoboy deixou de ver a lista aberta de pedidos da central: só recebe as ofertas feitas para ele.
- Entrega agendada entra no despacho 30 minutos antes do horário marcado.

**Técnico**
- Migration `202610110006_despacho_ofertas`:
  - modelo `DispatchOffer` (`OFERTADA | ACEITA | RECUSADA | EXPIRADA | CANCELADA`, tentativa, `expiresAt`);
  - `Pedido.tentativasDespacho` e `Pedido.despachoManual`;
  - `OrganizationSettings.despachoTtlSegundos` (90) e `despachoMaxTentativas` (3).
- `src/lib/despacho.ts`:
  - `ofertarPedido` (idempotente, sob `comPedidoBloqueado`; usa o score de `alocacao.ts` com "online" como disponibilidade);
  - `aceitarOferta` (oferta marcada com `updateMany` condicional + `reservarMotoboy` atômico);
  - `recusarOferta`, `reofertarPedido` (novo ciclo) e `processarDespacho` (varredura do job).
- `pedido-status.ts` passa a expor `reservarMotoboy` e `encerrarOfertas`. Cancelar o pedido ou atribuí-lo na mão encerra as ofertas abertas. O motoboy não aceita mais pelo `PATCH` (`podeAlterarPedido`).
- Rotas:
  - `GET /api/despacho/ofertas` e `POST /api/despacho/ofertas/[id]` (motoboy);
  - `GET/POST /api/despacho/fila` (gestão);
  - `POST /api/jobs/despacho`, com `Authorization: Bearer CRON_SECRET` comparado em tempo constante; sem o segredo a rota fica desligada.
- `POST /api/pedidos` dispara a primeira oferta. `GET /api/pedidos` do motoboy lista só os pedidos dele.
- Job: serviço `despacho-cron` no `docker-compose.yml` (curl a cada 15 s). `CRON_SECRET` foi para o `.env.production.example`, e o boot avisa se ele faltar.
- UI:
  - app do motoboy com ofertas, contagem regressiva, aceitar e recusar;
  - `/dashboard/despacho` com fila manual (atribuir e ofertar de novo) e ofertas em andamento;
  - aviso de fila manual no painel.
- Testes (`despacho.test.ts`):
  - **concorrência:** 5 aceites simultâneos + atribuição manual + motoboy errado → só um vence;
  - **expiração** gera oferta ao próximo;
  - **3 tentativas** → fila manual e "ofertar de novo";
  - também: ordem pelo score, recusa, sem ninguém online, sem duas ofertas simultâneas ao mesmo motoboy, cancelamento, pedido novo pela API, motoboy bloqueado no `PATCH` e autenticação do job;
  - isolamento cobrindo as 4 rotas novas;
  - testes antigos de concorrência adaptados à atribuição pela gestão.

  Total: 162 testes.

### Etapa 5 — Marca da central (white-label básico) (2026-10-11)

**Na prática**
- Em **Painel → Marca**, o dono de uma central no plano **Marca própria** envia o logo e define o nome de exibição e a cor principal.
- A marca aparece:
  - no **link de rastreio** que o cliente final recebe;
  - na **tela de login da central** (`/o/nome-da-central/login`);
  - no **app instalado no celular** (PWA), com nome, cor e ícone da central.
- Nos planos Essencial e Central aparece a marca do Entrega Pra Mim. A tela explica que o recurso é do plano Marca própria.
- Toda central ganha um **link de acesso próprio** (copiável na tela de Marca). Quem entra por ele cai direto naquela central.
- O despachante vê a configuração de marca, mas só o dono altera.

**Técnico**
- Sem migration: os campos `nomeExibicao`, `logoArquivo` e `corPrimaria` de `OrganizationSettings` já existiam.
- `src/lib/marca.ts`: `marcaPermitida(plano)`, `marcaPublica(slug)` e validação de nome de arquivo. Logo e cor só são expostos no plano `MARCA_PROPRIA`.
- Rotas:
  - `GET/PUT /api/organizacao/marca` (PUT: dono e plano Marca própria; cor `#RRGGBB`);
  - `POST/DELETE /api/organizacao/marca/logo` (multipart; JPG/PNG/WebP reconhecidos pelos bytes, como no comprovante; SVG recusado; até 1 MB; `LOGO_DIR`);
  - `GET /api/publico/organizacoes/[slug]` e `.../logo`;
  - `GET /o/[slug]/manifest.webmanifest`;
  - página `/o/[slug]/login`, que após o login troca a sessão para aquela central.
- O rastreio público lê logo e cor pela mesma regra de plano.
- Deploy: volume `logos` em `docker-compose.yml` (`LOGO_DIR=/app/storage/logos`) e diretório criado no `Dockerfile`.
- UI: `/dashboard/marca` (item "Marca" no menu), com prévia do rastreio.
- Testes:
  - `marca.test.ts`: plano, permissão do dono, cor inválida, SVG e arquivo grande recusados, logo servido, marca do EPM fora do plano, manifest por central;
  - isolamento cobrindo as 4 rotas novas.

  Total: 149 testes.

### Etapa 4 — Fechamento do dia/mês (2026-10-11)

**Na prática**
- Em **Painel → Fechamento**, o dono escolhe o período: hoje, ontem, este mês, mês passado ou datas livres. O sistema mostra duas visões:
  - **Por motoboy:** corridas, km, valor das corridas, repasse (70% por padrão, ajustável em Preços), dinheiro que o motoboy recebeu em mãos e o **saldo do acerto**. Positivo é o que a central paga a ele; negativo é o que ele devolve.
  - **Por empresa cliente:** corridas, km, valor total, quanto já foi pago e quanto falta cobrar.
- Botão **Exportar CSV** nas duas visões. O arquivo abre direto no Excel em português (separador ";" e vírgula nos centavos).
- O relatório só lê os dados: não mexe em saldo nem em dinheiro.
- Entram as corridas entregues no período, pela hora de entrega no fuso da central. Uma corrida entregue às 23h30 conta naquele dia.

**Técnico**
- `src/lib/fechamento.ts`:
  - `porMotoboy` e `porCliente` fazem as contas em `Prisma.Decimal` com `money()`;
  - `inicioDoDia` calcula a meia-noite no fuso da central;
  - `gerarCsv` grava com BOM UTF-8 e protege contra fórmula no Excel (CSV injection).
- `GET /api/fechamento?de&ate&visao=motoboy|cliente[&formato=csv]`, só para a gestão, com período de até 1 ano. Lê só `Pedido` + `Pagamento`.
- Sem migration: `OrganizationSettings.repasseMotoboy` já existia. Ele passa a ser editado pela tabela de preço (`PUT /api/organizacao/precos`).
- UI: `/dashboard/fechamento` (item "Fechamento" no menu) e o campo "Repasse ao motoboy (%)" em Preços.
- Testes:
  - unitários de agregação, saldo negativo, CSV e fuso;
  - integração com período no fuso, exclusão de outra central, CSV, permissão, nenhum lançamento em saldo e período inválido;
  - isolamento: o caso do fechamento agora pega vazamento (validado injetando o erro), e todas as listagens exigem resposta 200.

  Total: 141 testes.

### Etapa 3 — Link público de rastreio e portal da empresa cliente (2026-10-11)

**Na prática**
- Todo pedido tem um **link de rastreio** (botão "Link de rastreio" no pedido, com cópia e envio pelo WhatsApp). Quem recebe a entrega acompanha sem criar conta: status, horários, primeiro nome do entregador e previsão aproximada.
- O mapa com a posição do motoboy aparece **só enquanto o pedido está "em entrega"**. Antes disso, revelaria onde fica o remetente. Depois da entrega, o link mostra a foto do comprovante.
- O link nunca mostra telefone, documento, valor nem o endereço completo, só bairro e cidade.
- O cadastro deixou de ser aberto. Motoboys, empresas clientes e despachantes entram por **convite**: a central gera o link em **Painel → Convites** e manda pelo WhatsApp.
- Cada link vale uma vez e expira em 7 dias, por padrão. Pode ser preso a um e-mail ou revogado.
- Quem já tem conta em outra central usa o mesmo e-mail e senha.
- Só o dono convida despachantes.
- O cadastro público agora é **"Criar minha central"**: gera a central e o dono, no plano Essencial e com status pendente. O dono consegue entrar, mas vê "aguardando ativação" até a equipe da plataforma ativar em **Painel → Centrais**, que só o superadmin vê.
- O painel `/cliente` continua sendo o portal da empresa cliente, agora sempre dentro da central que a convidou.

**Técnico**
- Migration `202610110005_rastreio_convites`:
  - `Pedido.trackingToken` (único, 43 caracteres aleatórios, gerado na criação; pedidos antigos ganham token na primeira vez em `POST /api/pedidos/[id]/rastreio-publico`);
  - modelo `Convite` (papel, `tokenHash` SHA-256, e-mail opcional, `expiresAt`, `usadoEm`).
- Rotas públicas, todas sob `/api/publico/*` (o `public-api.ts` libera só GET/POST) e com rate limit por IP:
  - `GET /api/publico/rastreio/[token]` e `.../comprovante`;
  - `GET/POST /api/publico/convites/[token]` (aceite atômico com `updateMany` condicional);
  - `POST /api/publico/centrais`.
- Rotas autenticadas:
  - `GET/POST /api/convites` e `DELETE /api/convites/[id]` (gestão);
  - `GET /api/plataforma/organizacoes` e `PATCH /api/plataforma/organizacoes/[id]` (superadmin: status e plano).
- `POST /api/clientes` e `POST /api/motoboys` deixaram de ser públicos e viraram cadastro direto pela gestão da central. `organizacaoPadrao` foi removido.
- Libs novas:
  - `src/lib/contas.ts`: `vincularConta` reaproveita conta existente conferindo a senha, com mensagem única que não revela se o e-mail existe; também tem os perfis por central e `gerarSlug`;
  - `src/lib/tokens.ts`;
  - `src/lib/rastreio-publico.ts`.
- UI:
  - páginas `/r/[token]`, `/convite/[token]` e `/registro` ("criar minha central");
  - `/dashboard/convites` e `/dashboard/plataforma`;
  - componente `CompartilharRastreio`;
  - aviso de central pendente ou suspensa no painel.
- Testes:
  - `convites-centrais.test.ts`: conta nova, e-mail preso, conta existente com senha certa e errada, aceites concorrentes, revogação, despachante, central pendente → ativação, privacidade do rastreio;
  - isolamento cobrindo as 10 rotas novas.

  Total: 132 testes.

### Etapa 2 — Preço por central e limites do plano (2026-10-11)

**Na prática**
- Cada central monta a própria tabela de preço em **Painel → Preços**: valor por km, corrida mínima, acréscimo por tipo de serviço e preço fixo por bairro de destino. A tela também simula o preço de uma corrida.
- Só o dono da central altera a tabela. O despachante pode consultar.
- O preço é calculado quando o pedido é criado e fica congelado nele: mudar a tabela depois não altera pedidos já feitos.
- O sistema respeita o plano contratado:

  | Plano | Motoboys ativos | Entregas por mês |
  |---|---|---|
  | Essencial | 5 | 600 |
  | Central | 20 | 2.500 |
  | Marca própria | 50 | 6.000 |

- Passou do limite de entregas, o pedido continua sendo aceito e a entrega conta como excedente (R$ 0,10 cada). O dono vê um aviso no painel. Acima de 120% do limite, novos pedidos são bloqueados com uma mensagem clara.
- O painel mostra o plano, as entregas do mês e os motoboys ativos em relação ao limite.
- A tela de nova entrega do cliente mostra o preço por km da tabela da central dele.
- Rotas e endereços repetidos saem de um cache, sem nova chamada paga ao Google Maps. Cada chamada real é contada por central.

**Técnico**
- Modelos: `PricingRule` (1 por org: `precoPorKm`, `valorMinimo`, `multAgendada | multDocumentos | multExpressa`), `PricingBairro` (bairro normalizado, único por org) e `UsageCounter` (org + mês `AAAA-MM` no fuso da central; `entregas`, `chamadasMaps`).
- Migration `202610110004_precos_uso`: cria as tabelas, copia a tabela global antiga (R$ 3/km; 1,0/1,2/1,5) para cada central existente e preenche o histórico de entregas por mês.
- `src/lib/pricing.ts`: `calcularPrecoComRegra` (bairro fixo → valor base; multiplicador; mínimo) e `normalizarBairro`. `calcularPreco` continua com a regra padrão, para a landing. `src/lib/pricing-org.ts` carrega a regra da central.
- `src/lib/planos.ts` (limites e `situacaoEntregas`) e `src/lib/uso.ts` (`registrarEntrega` na mesma transação da criação do pedido; `verificarLimiteMotoboys` no cadastro e na aprovação; `registrarChamadaMaps`; `lerUso`).
- `src/lib/cache.ts`: Redis com alternativa em memória. `google-maps.ts` faz cache de rota (24 h) e geocodificação (30 dias) e conta chamadas por `organizationId`.
- Rotas novas: `GET/PUT /api/organizacao/precos` (PUT só OWNER) e `GET /api/organizacao/uso`. `POST /api/pedidos` e `POST /api/rotas` usam a tabela da central, e a resposta do pedido pode trazer `aviso`.
- UI: `/dashboard/precos`, `PlanoUsoCard` no painel e item "Preços" no menu.
- Testes:
  - unitários de preço, planos e cache do Maps;
  - integração com bairro fixo, aviso e bloqueio do limite, preço congelado após a tabela mudar e o status avançar, limite de motoboys e permissão do dono;
  - isolamento cobrindo as rotas novas.

  Total: 116 testes.

### Etapa 1 — Fundação multi-tenant (2026-10-11)

**Na prática**
- Várias centrais usam o mesmo sistema, e nenhuma vê os dados da outra: pedidos, motoboys, clientes, endereços, pagamentos, avaliações, chat e comprovantes ficam presos à central.
- A instalação atual virou a "Central Principal". Todos os dados existentes foram para ela e tudo continua funcionando.
- Quem pertence a mais de uma central escolhe a central ativa no topo da tela. O papel muda conforme a central: dono, despachante, cliente ou entregador.
- O antigo administrador virou **superadmin** da plataforma (equipe Impulsio). Ele pode entrar em qualquer central para dar suporte e continua como dono da Central Principal.
- A plataforma deixou de tirar 15% da corrida. A taxa agora é uma configuração por central, com padrão 0. Pagamentos antigos mantêm os valores já gravados.
- Remover um motoboy ou cliente tira essa pessoa só da central atual. A conta só é apagada se ela não estiver em nenhuma outra central.

**Técnico**
- Modelos novos: `Organization` (slug único, `plano`, `status`), `OrganizationMember` (papel `OWNER | DISPATCHER | CLIENT | DRIVER`, único por org+usuário) e `OrganizationSettings` (marca, `taxaPlataforma` padrão 0, `repasseMotoboy` padrão 0,70, fuso).
- `organizationId` em `Motoboy`, `Cliente`, `Endereco`, `Pedido`, `Pagamento`, `Avaliacao`, `Mensagem`, `SaldoMotoboy`, `TransacaoMotoboy` e `AuditLog` (opcional neste último), com índices `(organizationId, ...)`.
- Unicidade por central: `Motoboy (org, userId | cnh | veiculoPlaca)` e `Cliente (org, userId | cpfCnpj)`. `User.email` continua global.
- `UserRole`: `ADMIN` → `SUPERADMIN`.
- Migrations: `202610110001_org_expand` (colunas opcionais), `202610110002_org_backfill` (Central Principal, memberships e preenchimento), `202610110003_org_contract` (NOT NULL e troca de uniques). Validadas sobre dados no formato antigo e em banco vazio.
- Sessão: `activeOrganizationId`, `orgRole`, `orgStatus` e `motoboyId`/`clienteId` resolvidos na central ativa (`src/lib/org-context.ts`). A troca usa `update()` do NextAuth, com membership validada no banco. A revalidação acontece a cada 5 min.
- `auth-helpers.ts`: `requireOrgAccess(papéis?)`, `requireGestor`, `requireOwner`, `requireSuperadmin`. Os helpers de posse (`requirePedidoAccess`, `requireClienteOwnership`, `requireMotoboyOwnership`) respondem 404 para recurso de outra central. `pedido-permissions.ts` e `pedido-status.ts` passam a usar o papel na org.
- Todas as rotas de `src/app/api` filtram por `organizationId`. Chat e comprovante deixaram de comparar `userId` direto. Rota nova: `GET /api/organizacoes`. Componente `OrgSwitcher` no painel e no cabeçalho. O middleware de páginas roteia pelo papel na org.
- `dividirPagamento(total, taxa)` usa a taxa da central (padrão 0).
- Cadastro público continua entrando na central padrão (`DEFAULT_ORGANIZATION_SLUG`) até a Etapa 3.
- Scripts (`create-admin`, `seed-demo`, `seed-preview`, `create-demo-users`) adaptados. `create-admin` aceita `ORG_SLUG` para dar o papel de OWNER.
- Testes: `tests/integration/isolamento-orgs.test.ts` cria duas centrais e prova, em todas as rotas, que a A não lê, lista, altera nem baixa dados da B. A suíte falha se surgir rota sem caso. Também cobre fixtures multi-tenant e taxa 0 por padrão. Total: 103 testes.

## [1.4.0] - 2026-01-30

### Fase 4: Sistema de Pagamentos

#### Adicionado
- **Pagamento PIX**
  - Geração de QR Code (simulado, pronto para gateway real)
  - Código copia e cola
  - Expiração automática (30 min)
  - Polling para verificação de status
  - Componente `PixPayment` com timer visual

- **Pagamento com Cartão**
  - Formulário de cartão com validação
  - Algoritmo de Luhn para validação de número
  - Detecção automática de bandeira (Visa, Mastercard, Elo, etc.)
  - Validação de data de validade e CVV
  - Suporte a crédito e débito

- **Pagamento em Dinheiro**
  - Registro do pagamento pendente
  - Confirmação pelo motoboy na entrega
  - Botão de confirmação na tela do pedido

- **Fluxo de Checkout**
  - Etapa de pagamento integrada ao criar pedido
  - Seleção de método de pagamento
  - Redirecionamento automático após aprovação
  - Cancelamento e retry de pagamento

- **Split de Pagamento**
  - Taxa da plataforma: 15%
  - Valor do motoboy: 85%
  - Cálculo automático na criação do pagamento

- **Saldo do Motoboy**
  - Modelo `SaldoMotoboy` para controle de ganhos
  - Modelo `TransacaoMotoboy` para histórico
  - Crédito automático ao confirmar pagamento
  - Página de ganhos `/motoboy/ganhos`
  - Exibição de saldo disponível, pendente e total

- **Interface do Motoboy**
  - Card de ganhos na dashboard
  - Página detalhada de transações
  - Filtros por tipo de transação
  - Botão de saque (em desenvolvimento)

- **Exibição de Pagamento**
  - Status do pagamento nas páginas de pedido
  - Informações do cartão (últimos 4 dígitos)
  - Data de aprovação
  - Método de pagamento utilizado

#### Arquivos Criados
- `src/lib/pagamentos.ts` - Biblioteca de pagamentos
- `src/app/api/pagamentos/route.ts` - API criar/listar pagamentos
- `src/app/api/pagamentos/[id]/route.ts` - API verificar/cancelar
- `src/app/api/motoboys/[id]/saldo/route.ts` - API saldo do motoboy
- `src/app/api/motoboys/[id]/transacoes/route.ts` - API transações
- `src/components/payment/PaymentForm.tsx` - Formulário de pagamento
- `src/components/payment/PixPayment.tsx` - Componente PIX
- `src/app/(motoboy)/motoboy/ganhos/page.tsx` - Página de ganhos

#### Modificados
- `prisma/schema.prisma` - Modelos Pagamento, SaldoMotoboy, TransacaoMotoboy
- `src/app/(cliente)/cliente/nova-entrega/page.tsx` - Fluxo com pagamento
- `src/app/(cliente)/cliente/pedido/[id]/page.tsx` - Exibição de pagamento
- `src/app/(motoboy)/motoboy/page.tsx` - Card de ganhos
- `src/app/(motoboy)/motoboy/pedido/[id]/page.tsx` - Confirmação dinheiro
- `src/app/api/pedidos/[id]/route.ts` - Include pagamento

#### Configurações
```typescript
// Taxa da plataforma
taxaPlataforma: 0.15  // 15%

// Expiração do PIX
pixExpiracaoMinutos: 30
```

#### Métodos de Pagamento
| Método | Status |
|--------|--------|
| PIX | Simulado (pronto para Mercado Pago/Stripe) |
| Cartão Crédito | Simulado (90% aprovação) |
| Cartão Débito | Simulado (90% aprovação) |
| Dinheiro | Confirmação manual pelo motoboy |

---

## [1.3.0] - 2026-01-30

### Fase 3: Chat + Comprovante com Foto

#### Adicionado
- **Sistema de Chat**
  - Modelo `Mensagem` no banco de dados
  - API `GET/POST /api/pedidos/[id]/mensagens`
  - Componente `ChatBox` com chat flutuante
  - Indicador de mensagens não lidas
  - Marcação de leitura automática
  - Polling a cada 5 segundos
  - Timestamps e indicadores (✓/✓✓)

- **Comprovante de Entrega**
  - API `GET/POST /api/pedidos/[id]/comprovante`
  - Componente `PhotoCapture` para captura de fotos
  - Suporte a câmera traseira do dispositivo
  - Upload da galeria como alternativa
  - Preview antes de enviar
  - Validação de tipo (JPG, PNG, WebP) e tamanho (5MB)
  - Armazenamento em `/public/uploads/comprovantes/`

- **Integração nas Páginas**
  - Chat entre cliente e motoboy durante entrega
  - Foto obrigatória para confirmar entrega
  - Visualização do comprovante pelo cliente

#### Arquivos Criados
- `src/app/api/pedidos/[id]/mensagens/route.ts`
- `src/app/api/pedidos/[id]/comprovante/route.ts`
- `src/components/chat/ChatBox.tsx`
- `src/components/camera/PhotoCapture.tsx`
- `public/uploads/comprovantes/.gitkeep`

#### Modificados
- `prisma/schema.prisma` - Adicionado modelo Mensagem
- `src/app/(cliente)/cliente/pedido/[id]/page.tsx` - Chat e visualização de comprovante
- `src/app/(motoboy)/motoboy/pedido/[id]/page.tsx` - Chat e captura de foto

---

## [1.2.0] - 2026-01-30

### Fase 2: Rastreamento em Tempo Real + Notificações

#### Adicionado
- **Rastreamento ao Vivo**
  - Componente `TrackingMap` com Google Maps
  - Marcadores coloridos (origem, destino, motoboy)
  - Rota desenhada entre pontos
  - Centralização automática no motoboy

- **Compartilhamento de Localização**
  - Hook `useLocationSharing` para motoboys
  - API `GET/POST /api/motoboys/[id]/localizacao`
  - Indicador visual de compartilhamento ativo
  - Uso da API de Geolocalização do navegador

- **Sistema de Notificações**
  - Hook `useNotifications` para push notifications
  - Hook `useTracking` para rastreamento com polling
  - API `GET /api/pedidos/[id]/rastreamento`
  - Toast notifications com react-hot-toast
  - Alertas de mudança de status
  - Notificação de novos pedidos

- **Melhorias na Interface**
  - Indicador de localização sendo compartilhada
  - ETA (tempo estimado de chegada)
  - Botão para solicitar permissão de notificação

#### Arquivos Criados
- `src/app/api/motoboys/[id]/localizacao/route.ts`
- `src/app/api/pedidos/[id]/rastreamento/route.ts`
- `src/components/maps/TrackingMap.tsx`
- `src/hooks/useTracking.ts`
- `src/hooks/useNotifications.ts`

#### Modificados
- `src/app/providers.tsx` - Adicionado Toaster
- `src/app/(cliente)/cliente/pedido/[id]/page.tsx` - Rastreamento e notificações
- `src/app/(motoboy)/motoboy/page.tsx` - Compartilhamento de localização e toasts

#### Dependências Adicionadas
- `react-hot-toast`

---

## [1.1.0] - 2026-01-30

### Fase 1: Dashboard com Gráficos + Dark Mode + PWA

#### Adicionado
- **Gráficos no Dashboard**
  - Componente `FaturamentoChart` - Gráfico de área
  - Componente `PedidosPorDiaChart` - Gráfico de barras
  - Componente `StatusPedidosChart` - Gráfico de pizza
  - Dados simulados para demonstração

- **Dark Mode**
  - Componente `ThemeToggle` para alternar tema
  - Suporte a tema do sistema
  - Persistência via localStorage
  - Estilos dark mode em todas as páginas

- **PWA (Progressive Web App)**
  - Arquivo `manifest.json` configurado
  - Meta tags para PWA no layout
  - Ícones para instalação

#### Arquivos Criados
- `src/components/charts/DashboardCharts.tsx`
- `src/components/ui/ThemeToggle.tsx`
- `public/manifest.json`

#### Modificados
- `src/app/layout.tsx` - Meta tags PWA
- `src/app/providers.tsx` - ThemeProvider
- `src/app/globals.css` - Variáveis CSS dark mode
- `src/app/(dashboard)/dashboard/page.tsx` - Gráficos e ThemeToggle
- `src/app/(cliente)/cliente/page.tsx` - ThemeToggle
- `src/app/(motoboy)/motoboy/page.tsx` - ThemeToggle

#### Dependências Adicionadas
- `recharts`
- `date-fns`
- `next-themes`

---

## [1.0.0] - 2026-01-30

### Release Inicial

#### Adicionado
- **Autenticação**
  - Login/Registro com NextAuth.js
  - Suporte a 3 roles: Admin, Cliente, Motoboy
  - Proteção de rotas por role
  - Hash de senha com bcryptjs

- **Painel do Cliente**
  - Dashboard com pedidos ativos e histórico
  - Criação de pedidos com cálculo de rota
  - 3 tipos de serviço: Expressa, Agendada, Documentos
  - Acompanhamento de status
  - Cancelamento de pedidos
  - Avaliação de entregas

- **Painel do Motoboy**
  - Dashboard com status e pedidos
  - Toggle online/offline
  - Lista de pedidos disponíveis
  - Aceitação e gerenciamento de entregas
  - Fluxo de status completo
  - Histórico com estatísticas

- **Painel Administrativo**
  - Dashboard com métricas gerais
  - Gerenciamento de pedidos
  - Gerenciamento de motoboys
  - Gerenciamento de clientes

- **APIs REST**
  - CRUD completo para todas entidades
  - Validação com Zod
  - Tratamento de erros padronizado

- **Integração Google Maps**
  - Cálculo de rotas e distâncias
  - Geocodificação de endereços
  - Estimativa de tempo

- **Sistema de Preços**
  - Base: R$ 3,00/km
  - Multiplicadores por tipo de serviço
  - Cálculo automático

- **Algoritmo de Alocação**
  - Score baseado em proximidade (40%)
  - Score baseado em avaliação (35%)
  - Score baseado em tempo ocioso (25%)

#### Estrutura do Banco de Dados
- User (usuários base)
- Motoboy (dados do entregador)
- Cliente (dados do cliente)
- Endereco (endereços salvos)
- Pedido (entregas)
- Avaliacao (ratings)
- Disponibilidade (agenda do motoboy)
- Account/Session (NextAuth)

#### Dependências Principais
- Next.js 14+
- TypeScript 5+
- Tailwind CSS 3+
- Prisma 5+
- NextAuth.js 4+
- Zod
- bcryptjs
- @googlemaps/js-api-loader

---

## Legenda

- **Adicionado**: Novas funcionalidades
- **Modificado**: Alterações em funcionalidades existentes
- **Removido**: Funcionalidades removidas
- **Corrigido**: Correções de bugs
- **Segurança**: Correções de vulnerabilidades
