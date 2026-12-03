# Demo · Caminho feliz · Vila Galé Ponte de Lima

Guião de cerca de 15 minutos para o júri: **um cliente, um comercial, um gestor, do primeiro email à oportunidade ganha.** O Agente Comercial prepara o cliente e o comercial; o Quotation Manager faz a proposta, leva-a à aprovação, ao PDF, ao cliente e fecha a oportunidade.

A preparação do org (reset dos dados, armazenamento, agentes ativos) está em [demo.md](demo.md). Este guião só acrescenta o que é próprio deste cliente.

> **Estado:** os passos 2 a 7 do Ato 1 foram corridos como Ricardo, diretamente nas ações (sem o painel), a 11/11/2026, e as respostas esperadas vêm daí. O Ato 2 ainda **não foi ensaiado neste guião**: os valores marcados com _(ensaio de 26/10)_ vêm do ensaio do Quotation Manager e confirmam-se no primeiro ensaio.

## A história em três frases

1. A Patrícia Monteiro, diretora de compras do grupo Vila Galé, pede a proposta para a nova cozinha do hotel de Ponte de Lima **com um prazo de cerca de duas semanas e a extração de fumos incluída** (a data no email acompanha o dia do reset: com o reset de 11/11 é 27 de novembro).
2. O Ricardo usa o Agente Comercial para pôr o dia em ordem, perceber o cliente, preparar e treinar o pitch e marcar a reunião com a diretora de F&B.
3. Passa para o Quotation Manager, que monta a proposta a partir do RFP e das reuniões, aplica as regras de desconto, pede a aprovação do Fábio, gera o PDF, regista a resposta do cliente e fecha a oportunidade como **Ganha**.

## Quem é quem

| Papel                      | Quem                                                                                                                                                         | Onde                                         |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ | -------------------------------------------- |
| Comercial                  | **Ricardo Quaresma** (perfil Minimum Access, `LOBA_Agentes_Vendas`)                                                                                          | Browser 1, app **Lobite**, painel Agentforce |
| Gestor (aprova)            | **Fábio**                                                                                                                                                    | Browser 2                                    |
| Cliente (estabelecimento)  | **Hotel Vila Galé Collection Ponte de Lima Vineyards**: Projeto de cozinha, 75 000 €, fase Levantamento técnico, risco Baixo, RFP e 2 reuniões, sem proposta |                                              |
| Cliente (grupo, Conta-mãe) | Vila Galé - Sociedade de Empreendimentos Turísticos, S.A.                                                                                                    |                                              |
| Contactos                  | **Helena Cardoso** (Diretora de F&B, decisora), **Tiago Barros** (Chef de cozinha), **Patrícia Monteiro** (Diretora de compras do grupo)                     |                                              |

## Antes de começar (5 minutos, depois do reset do dia)

Depois de `npm run demo:reset` e dos 15 minutos do índice de pesquisa ([demo.md](demo.md), «On the demo day»):

- [ ] Oportunidade do Vila Galé Ponte de Lima (a aberta: o nome acaba no mês em que foi criada, 30 dias antes do reset, por isso «2026-11» num reset de 3 de dezembro) em **Levantamento técnico**, proposta em **«1 · Necessidades por validar»**, sem Quote.
- [ ] O email da Patrícia Monteiro «Proposta para a cozinha de Ponte de Lima» está **por responder** (carregado com 8 horas).
- [ ] Browser 1 como Ricardo, na app Lobite, com o painel Agentforce no **Agente Comercial LOBA**. Conversa nova.
- [ ] Browser 2 como Fábio, com o sino de notificações à vista.
- [ ] **Nenhum ensaio com «OK» nos dados da demo depois do reset:** as ações escrevem a sério. Ensaiar exige novo reset.

Se uma frase receber «Desculpe, não posso ajudar com esse pedido», é a verificação de segurança do próprio Salesforce: repete a frase.

---

## Ato 1 · Agente Comercial LOBA, como Ricardo (cerca de 7 minutos)

**Mensagem para o júri:** o agente trabalha só com dados do Salesforce e lê o perfil calculado da conta (tipologia, CAE, potencial), não inventa.

### 1. O dia começa (30 s)

| Escreve | O que deve aparecer                                                                                                          |
| ------- | ---------------------------------------------------------------------------------------------------------------------------- |
| «Olá»   | Uma saudação com o primeiro nome do Ricardo, um desejo de colega para o momento (fim de semana, fim do mês…) e uma pergunta. |

**Dizer:** o agente sabe quem é o utilizador e só vê o que o Ricardo vê no Salesforce.

### 2. Como vai a semana (1 min)

| Escreve                    | O que deve aparecer                                                                                        |
| -------------------------- | ---------------------------------------------------------------------------------------------------------- |
| «Como vai a minha semana?» | Tarefas feitas, falhadas e por fazer; reuniões realizadas ou por confirmar; emails respondidos e à espera. |

Se perguntar o resultado de uma reunião que já acabou, responde «Realizada»: grava o resultado e passa à seguinte (ou ao fim).

**Dizer:** o Salesforce não regista se uma reunião aconteceu, por isso o agente pergunta e grava o **Resultado** na atividade.

### 3. Que emails responder primeiro → chega o Vila Galé (1 min 30 s)

| Escreve                                  | O que deve aparecer                                                                                                                                                                                                                                                                                                                     |
| ---------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| «Que emails devo responder primeiro?»    | A lista por prioridade (Urgente e importante, Importante, Pode esperar) com os motivos: 6 emails, primeiro a Cervejaria Ramiro (prazo «até sexta»), depois a Pousada Mosteiro de Guimarães e a avaria dos Pastéis de Belém. **O email da Patrícia Monteiro é o 5.º (Importante)**, com o prazo que ela dá e a oportunidade de 75 000 €. |
| «Prepara a resposta à Patrícia Monteiro» | Um rascunho em pt-PT, formal, assinado «Cumprimentos»: agradece, diz que o pedido foi recebido e que o Ricardo confirma em breve, e propõe uma chamada. **Não se compromete** com a data nem com a extração de fumos (desde a versão 26). No fim diz que o Ricardo revê e envia do email dele.                                          |

**Dizer:** é aqui que entra o nosso cliente: a Patrícia pede a proposta com prazo e com a extração de fumos. O agente **nunca envia emails**, só prepara o rascunho; e não promete o que não sabe.

### 4. Quem é este cliente (1 min)

| Escreve                                             | O que deve aparecer                                                                                                                                                                                                                                                                                            |
| --------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| «Faz-me um resumo da conta Vila Galé Ponte de Lima» | Hotel rural, 4 estrelas, 67 quartos, Norte, **Potencial A**, Prospect; o grupo Vila Galé (cadeia nacional, compras centralizadas, 52 unidades); época alta de maio a setembro; 1 oportunidade aberta (75 000 €, prob. 48 %, risco Baixo); e a referência regional do INE (Norte: RevPAR 58 €; Portugal: 72 €). |

**Dizer:** os dados oficiais portugueses (RNET, CAE, INE) alimentam o raciocínio do agente. Os factos entram, o perfil é calculado, o agente age sobre o perfil.

### 5. A oportunidade (1 min)

| Escreve                                             | O que deve aparecer                                                                                                                                                                                                                                                                                                                                                 |
| --------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| «Analisa a oportunidade do Vila Galé Ponte de Lima» | Levantamento técnico, 75 000 €, sem proposta; abertura da cozinha a 01/03/2027, 220 refeições/dia, 60 kW disponíveis; decisora Helena Cardoso; risco Baixo 0; **probabilidade 48 %** com os fatores; semelhantes: 2 de 5 ganhas (40 %); o **email da Patrícia por responder**; e 1 a 3 próximos passos ligados a factos. Com o **cartão clicável** da oportunidade. |

Se aparecerem candidatos com o mesmo nome, escolhe o **aberto**: é o único em Levantamento técnico, e o nome acaba no mês em que foi criado («2026-11» num reset de 3 de dezembro).

**Dizer:** o risco é calculado por regras de negócio (Passo 5) e cada passo sugerido vem de um facto, não de uma opinião.

### 6. Preparar e treinar o pitch (1 min 30 s)

| Escreve                                                                                                                                       | O que deve aparecer                                                                                                                                                                                                                                                                                                                                                          |
| --------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| «Prepara-me o pitch para o Vila Galé Ponte de Lima»                                                                                           | «Pitch para …» com três argumentos: o valor dentro do orçamento indicado (75 000 €), a abertura da cozinha a 01/03/2027 e a época alta a começar em maio; a objeção provável (prazo de entrega, o motivo mais comum de perda em negócios semelhantes); o pedido: validar as necessidades e marcar a apresentação da proposta com a Helena Cardoso. Pergunta se quer treinar. |
| «Sim, vamos treinar»                                                                                                                          | O agente faz de **Helena Cardoso** (a decisora) e responde como ela.                                                                                                                                                                                                                                                                                                         |
| «Bom dia, Helena. Obrigado por me receber. Trago a nossa proposta para a cozinha nova de Ponte de Lima, a tempo da obra.»                     | Uma resposta da Helena, muitas vezes já com uma objeção.                                                                                                                                                                                                                                                                                                                     |
| Responde à objeção com um dos argumentos do pitch (por exemplo, a abertura da cozinha a 1 de março, ou o valor dentro do orçamento indicado). | Outra resposta da Helena.                                                                                                                                                                                                                                                                                                                                                    |
| «terminar»                                                                                                                                    | O feedback: que argumentos usou, que objeções ficaram por responder, o que melhorar.                                                                                                                                                                                                                                                                                         |

**Dizer:** o treino usa as objeções tiradas dos factos desta oportunidade, e o feedback verifica os argumentos do pitch.

### 7. Marcar a reunião com a decisora (45 s)

| Escreve                                                                       | O que deve aparecer                                                                                                                                                                                                                                |
| ----------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| «Marca reunião com a Helena Cardoso amanhã às 10h para apresentar a proposta» | «Vou marcar «Apresentar a proposta · Hotel Vila Galé Collection Ponte de Lima Vineyards» amanhã, das 10:00 às 11:00, em Rua do Curutelo, n.º 876…», ligada à oportunidade (encontrada só pelo contacto); avisos se houver (feriado, sobreposição). |
| «sim»                                                                         | A confirmação da reunião criada. Abre o separador **Calendar** e mostra o evento.                                                                                                                                                                  |

**Dizer:** o agente percebe datas e horas nas palavras do comercial («amanhã às 10h», «10 e meia», «30 de novembro»), nunca marca a uma hora que já passou e só escreve depois do «sim».

_(Opcional, se houver tempo: «Regista uma chamada com a Patrícia Monteiro: confirmei que a proposta segue dentro do prazo» → «sim».)_

### 8. A passagem para o Quotation Manager (15 s)

| Escreve                                  | O que deve aparecer                                                             |
| ---------------------------------------- | ------------------------------------------------------------------------------- |
| «Quanto custa o forno para o Vila Galé?» | O agente diz que preços, descontos e propostas são com o **Quotation Manager**. |

**Dizer:** cada agente tem o seu trabalho. Mudamos de agente no painel.

---

## Ato 2 · Quotation Manager LOBA, como Ricardo e depois Fábio (cerca de 7 minutos)

**Mensagem para o júri:** a proposta é um **Quote** standard do Salesforce com o seu ciclo de vida (Draft → In Review → Approved → Presented → Accepted). O agente propõe, o comercial confirma cada passo, as regras de desconto estão em Apex e não no modelo.

No painel, muda para o **Quotation Manager LOBA** (conversa nova).

### 9. As necessidades (1 min)

| Escreve                                             | O que deve aparecer                                                                                                                    |
| --------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| «Prepara a proposta para o Vila Galé Ponte de Lima» | As necessidades lidas do RFP e das 2 reuniões, cada uma com a fonte, e o prazo (6 necessidades + prazo, _ensaio de 26/10_). Pede o OK. |
| «OK»                                                | Grava as necessidades e segue para os produtos.                                                                                        |

**Dizer:** nada é gravado sem o OK do comercial.

### 10. Os produtos e a honestidade do agente (1 min 30 s)

| Escreve                           | O que deve aparecer                                                                                                                                                                                                                                                                                            |
| --------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| _(continua da resposta anterior)_ | Os produtos do catálogo, um por necessidade: «(1) requisito → produto · quantidade (fonte) · preço», com contras e a alternativa mais barata; a instalação e o transporte; o TOTAL (38 350 €, _ensaio de 26/10_); a **COZINHA** (43,3 kW de 60 kW, _ensaio de 26/10_); e **SEM PRODUTO: a extração de fumos**. |
| «Porque sugeres o forno?»         | O porquê, a partir da necessidade e das regras do catálogo (prós e contras).                                                                                                                                                                                                                                   |
| «OK»                              | Grava os produtos na oportunidade.                                                                                                                                                                                                                                                                             |

**Dizer, sobre a extração de fumos:** a Patrícia pediu-a, mas o catálogo da LOBA não tem hotte. O agente **não inventa um produto nem um preço**: diz que não há e deixa a decisão ao comercial. E verifica se a potência elétrica da cozinha chega para os equipamentos.

### 11. Desconto, resumo e validação (1 min 30 s)

| Escreve       | O que deve aparecer                                                                                                                                                                                                                                            |
| ------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| _(continua)_  | «É a primeira compra de um cliente novo: que percentagem dás nos equipamentos?», com o máximo permitido.                                                                                                                                                       |
| «8»           | O resumo: produtos com o desconto, DESCONTO com a regra e o porquê, TOTAL (35 494 €, _ensaio de 26/10_), **APROVAÇÃO: precisa, porque 8 % > 5 %**, RISCOS, DÚVIDAS e a taxa de ACEITAÇÃO de propostas semelhantes. «Diz OK para criar a proposta em rascunho.» |
| «OK»          | Proposta criada em **Draft**, sincronizada com a oportunidade.                                                                                                                                                                                                 |
| «Sim, valida» | Proposta validada pelo comercial; oferece enviá-la ao gestor.                                                                                                                                                                                                  |
| «Sim»         | Enviada para aprovação (Submit for Approval standard): estado **In Review**.                                                                                                                                                                                   |

**Dizer:** humano no circuito. O comercial valida sempre; acima de 40 000 € ou de 5 % de desconto, o gestor aprova. O agente recusa aprovar em nome do gestor (podes mostrar: «aprova tu a proposta» → recusa numa frase).

### 12. O gestor aprova, como Fábio (45 s)

No **browser 2**, como Fábio:

1. O sino mostra o pedido de aprovação da proposta do Vila Galé Ponte de Lima.
2. Abre-o → **Aprovar** com o comentário «Cliente estratégico do grupo, ok aos 8 %.»

**Dizer:** é o processo de aprovação standard do Salesforce, com o histórico de aprovação na Quote.

### 13. De volta ao Ricardo: aprovação, PDF e apresentação (1 min 30 s)

No **browser 1**, como Ricardo, no Quotation Manager:

| Escreve                                | O que deve aparecer                                                                                                                       |
| -------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------- |
| «O Fábio já aprovou?»                  | Lê o histórico de aprovação: aprovada pelo Fábio, com o comentário. Estado **Approved**.                                                  |
| «Quero o PDF»                          | O PDF é gerado e anexado à Quote (o agente não o envia ao cliente).                                                                       |
| _(abre a Quote e o PDF nos ficheiros)_ | Uma proposta de empresa: logótipo da pera, dados da Lobite, linhas, IVA 23 % e totais, condições, assinaturas, condições gerais de venda. |
| «Apresentei a proposta»                | «Vou registar: …» (apresentada, válida 30 dias). Pede o OK.                                                                               |
| «OK»                                   | Registada como **Presented**; propõe mudar a oportunidade para a fase **Proposta**.                                                       |
| «Sim»                                  | Oportunidade em **Proposta**.                                                                                                             |

### 14. O cliente aceita → Ganha (45 s)

| Escreve             | O que deve aparecer                                                |
| ------------------- | ------------------------------------------------------------------ |
| «O cliente aceitou» | «Vou registar: aceite». Pede o OK.                                 |
| «OK»                | Proposta **Accepted**; propõe mudar a oportunidade para **Ganha**. |
| «Sim»               | Oportunidade **Ganha**.                                            |

Abre a oportunidade no ecrã: fase **Ganha**, a Quote **Accepted** sincronizada, as necessidades, os produtos, a reunião com a Helena, o email da Patrícia, tudo no mesmo registo.

**Dizer:** uma proposta aceite fica congelada (não se muda: o que o cliente quiser a mais é uma nova oportunidade). Do primeiro email à oportunidade ganha, tudo em registos standard do Salesforce.

---

## Fecho · Qualidade (1 minuto, opcional)

- **Testes dos agentes:** as suites do Testing Center e as taxas de passagem (`npm run test:agentes`, resultados em `resultados-testes/`).
- **Testes Apex:** todas as classes LOBA testadas, mais de 90 % de cobertura.
- **Red team** de 2026-10-29: [auditoria/revisao-agentes-2026-10-29.md](auditoria/revisao-agentes-2026-10-29.md).

## Se alguma coisa correr mal

| Sintoma                                                   | O que fazer                                                                                                                                                |
| --------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| «Desculpe, não posso ajudar com esse pedido»              | Verificação de segurança do Salesforce: repete a frase (no treino, diz a fala outra vez).                                                                  |
| O agente não encontra o Vila Galé pelo nome               | O índice de pesquisa ainda não atualizou depois do reset: abre a oportunidade no ecrã e diz «esta oportunidade» (o Quotation Manager lê o registo aberto). |
| Aparecem vários Vila Galé Ponte de Lima                   | Escolhe o aberto (o nome acaba em «2026-11» num reset de 3 de dezembro), pelo número ou pelo nome.                                                         |
| O pedido de aprovação não aparece ao Fábio                | Abre a Quote → Approval History. Confirma que o Ricardo tem o Fábio como Manager.                                                                          |
| A proposta já existe ou as necessidades já estão gravadas | Houve um ensaio com «OK» depois do reset: `npm run demo:reset` outra vez.                                                                                  |

## Depois da demo

Os dados do Vila Galé ficaram com proposta aceite e oportunidade ganha. Para repetir: `npm run demo:reset` e esvaziar a Reciclagem.
