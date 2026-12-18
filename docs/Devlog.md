# Devlog — Entrega Pra Mim

Diário curto das sessões, mais novo no topo. O detalhe de cada mudança fica no `CHANGELOG.md`; as pendências, nas issues do quadro "Entrega Pra Mim".

## 2026-12-18 · Análise do projeto e pendências técnicas

**Na prática**
- Análise geral: produção no ar, fase 1 feita até o item 6; o que trava a primeira venda é comercial e jurídico (#19, #20, #21).
- Abertos para revisão: atualização de segurança do Next.js e do zod, deploy em um comando, testes mais estáveis e registro das falhas do webhook de pagamento.
- Pendências novas no quadro: recuperação de senha (#43), monitoramento de erros (#44) e cópia externa do backup (#45).

**Técnico**
- PR #46: `next` 16.4.6 e `zod` 4.6.7; `npm audit --omit=dev` sem avisos (Closes #42).
- PR #47: `fileParallelism: false` no Vitest (Closes #39; a falha não se repetiu localmente).
- PR #48: log do motivo das falhas em `api/pagamentos/stripe/webhook` (parte de #44).
- PR #49: `scripts/deploy.sh` para o Docker Compose; ainda não executado no servidor.
- #22 fechada: o guia já usava `prisma migrate deploy`.

**Próximo passo**
- Revisar e publicar os PRs #46 a #49, começando pelo #46.
- Decidir o destino do backup externo (#45) e o caminho da recuperação de senha (#43).
- Retomar as conversas com donos de central (#20) e a política de LGPD (#19).

## 2026-10-22 · Evolução operacional publicada

**Na prática**
- Está no ar o pacote de operação: despacho só para motoboy com GPS recente, agendamento no horário da central, valor do motoboy congelado por corrida, ocorrências, histórico, troca de motoboy, painel de atrasos, busca, acertos e novos campos na nova entrega.
- A central ou a empresa cliente avisa o destinatário pelo WhatsApp em um clique ("saiu para entrega" / "entregue").
- O pagamento online (Stripe Connect) está pronto e desligado até a decisão do provedor.

**Técnico**
- PR #38 (merge `e5e9393`): 2 migrations aplicadas no start do contêiner, com backup do banco antes. Pedidos antigos ficaram com o repasse marcado como estimado.
- PR #40 (merge `742092a`): `src/lib/public-api.ts` libera `POST /api/pagamentos/stripe/webhook` no proxy (a rota autentica pela assinatura).
- 181 testes (com MySQL), typecheck, lint e build ok; healthchecks e despacho-cron ok depois do deploy.

**Próximo passo**
- Decidir Stripe × Mercado Pago (#23).
- Provedor para o aviso automático por WhatsApp e domínio próprio por central (#16).
- Investigar o teste intermitente de preços (#39).
- Padronizar o comando de deploy (hoje `docker compose up -d --build` direto na VPS).
