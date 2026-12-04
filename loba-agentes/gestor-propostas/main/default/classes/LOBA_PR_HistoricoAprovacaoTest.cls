/**
 * Tests for LOBA_PR_HistoricoAprovacao. An approval process cannot be created in a test without an approval process in
 * the org, so the wording is tested on in-memory processes (the DTO), and the query path on a record without history.
 */
@IsTest
private class LOBA_PR_HistoricoAprovacaoTest {
  private static final Datetime SUBMITTED = Datetime.newInstanceGmt(
    2026,
    10,
    5,
    19,
    47,
    0
  );

  private static LOBA_PR_HistoricoAprovacao.Passo step(
    String status,
    String name,
    String who,
    Datetime moment,
    String comment,
    Boolean pending
  ) {
    LOBA_PR_HistoricoAprovacao.Passo step = new LOBA_PR_HistoricoAprovacao.Passo();
    step.estado = status;
    step.nome = name;
    step.quem = who;
    step.quando = moment;
    step.comentario = comment;
    step.pendente = pending;
    return step;
  }

  /** The dates below are Lisbon's (SUBMITTED is 20:47 there): set, since whoever runs the tests has a zone of their own. */
  private static void inLisbon() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Europe/Lisbon');
  }

  private static LOBA_PR_HistoricoAprovacao.Processo process(
    String status,
    List<LOBA_PR_HistoricoAprovacao.Passo> steps
  ) {
    LOBA_PR_HistoricoAprovacao.Processo process = new LOBA_PR_HistoricoAprovacao.Processo();
    process.estado = status;
    process.iniciado = SUBMITTED;
    process.passos = steps;
    return process;
  }

  /** A two-step approval where the first step approved and the second is still pending. */
  private static LOBA_PR_HistoricoAprovacao.Processo twoStepsPending() {
    return process(
      'Pending',
      new List<LOBA_PR_HistoricoAprovacao.Passo>{
        step(
          'Started',
          null,
          'Ricardo Fonseca',
          SUBMITTED,
          'Aprova, por favor',
          false
        ),
        step(
          'Approved',
          'Direcção Comercial',
          'Ana Gestora',
          SUBMITTED.addHours(1),
          'Segue para o CEO',
          false
        ),
        step('Pending', 'CEO', 'Rui Chefe', SUBMITTED.addHours(1), null, true)
      }
    );
  }

  @IsTest
  static void shouldNotCallAProposalApproved_WhenOnlyTheFirstStepApproved() {
    inLisbon();
    List<LOBA_PR_HistoricoAprovacao.Processo> processes = new List<LOBA_PR_HistoricoAprovacao.Processo>{
      twoStepsPending()
    };

    String history = LOBA_PR_HistoricoAprovacao.historyText(processes, null);
    String line = LOBA_PR_HistoricoAprovacao.summaryText(processes, null);

    Assert.isTrue(
      history.contains('Estado da aprovação: em aprovação'),
      history
    );
    Assert.isTrue(
      history.contains('À espera de Rui Chefe no passo «CEO» desde 05/10/2026'),
      history
    );
    Assert.isTrue(history.contains('A proposta não está aprovada.'), history);
    Assert.isTrue(
      history.contains(
        'Direcção Comercial: aprovado por Ana Gestora a 05/10/2026: «Segue para o CEO»'
      ),
      history
    );
    Assert.isTrue(
      history.contains(
        'Submetida por Ricardo Fonseca a 05/10/2026: «Aprova, por favor»'
      ),
      history
    );
    Assert.isTrue(line.contains('em curso desde 05/10/2026'), line);
    Assert.isTrue(line.contains('à espera de Rui Chefe no passo «CEO»'), line);
    Assert.isTrue(line.endsWith('Ainda não está aprovada.'), line);
    Assert.isFalse(line.startsWith('Aprovação: aprovada'), line);
  }

  @IsTest
  static void shouldSayApproved_OnlyWhenTheProcessStatusIsApproved() {
    inLisbon();
    LOBA_PR_HistoricoAprovacao.Processo done = twoStepsPending();
    done.estado = 'Approved';
    done.passos[2] = step(
      'Approved',
      'CEO',
      'Rui Chefe',
      SUBMITTED.addHours(2),
      'pode seguir',
      false
    );
    List<LOBA_PR_HistoricoAprovacao.Processo> processes = new List<LOBA_PR_HistoricoAprovacao.Processo>{
      done
    };

    String history = LOBA_PR_HistoricoAprovacao.historyText(processes, null);
    String line = LOBA_PR_HistoricoAprovacao.summaryText(processes, null);

    Assert.isTrue(history.contains('Estado da aprovação: aprovada'), history);
    Assert.isFalse(history.contains('não está aprovada'), history);
    Assert.isTrue(
      line.startsWith(
        'Aprovação: aprovada (aprovado por Rui Chefe a 05/10/2026: «pode seguir»)'
      ),
      line
    );
  }

  @IsTest
  static void shouldSayWhoRejectedAndWhy() {
    List<LOBA_PR_HistoricoAprovacao.Processo> processes = new List<LOBA_PR_HistoricoAprovacao.Processo>{
      process(
        'Rejected',
        new List<LOBA_PR_HistoricoAprovacao.Passo>{
          step('Started', null, 'Ricardo Fonseca', SUBMITTED, null, false),
          step(
            'Rejected',
            'Direcção Comercial',
            'Ana Gestora',
            SUBMITTED.addHours(3),
            'Desconto alto demais',
            false
          )
        }
      )
    };

    String line = LOBA_PR_HistoricoAprovacao.summaryText(processes, null);

    Assert.isTrue(line.contains('rejeitada (rejeitado por Ana Gestora'), line);
    Assert.isTrue(line.contains('«Desconto alto demais»'), line);
    Assert.isTrue(line.endsWith('Não está aprovada.'), line);
  }

  @IsTest
  static void shouldSayRemoved_AndListEarlierSubmissions() {
    inLisbon();
    LOBA_PR_HistoricoAprovacao.Processo removed = process(
      'Removed',
      new List<LOBA_PR_HistoricoAprovacao.Passo>{
        step('Started', null, 'Ricardo Fonseca', SUBMITTED, null, false),
        step(
          'Removed',
          'Direcção Comercial',
          'Ricardo Fonseca',
          SUBMITTED.addHours(1),
          null,
          false
        )
      }
    );
    LOBA_PR_HistoricoAprovacao.Processo earlier = process(
      'Rejected',
      new List<LOBA_PR_HistoricoAprovacao.Passo>()
    );
    earlier.iniciado = SUBMITTED.addDays(-3);

    String history = LOBA_PR_HistoricoAprovacao.historyText(
      new List<LOBA_PR_HistoricoAprovacao.Processo>{ removed, earlier },
      null
    );

    Assert.isTrue(history.contains('Estado da aprovação: retirada'), history);
    Assert.isTrue(history.contains('sem comentário'), history);
    Assert.isTrue(
      history.contains('Submissões anteriores') &&
      history.contains('02/10/2026: rejeitada'),
      history
    );
  }

  @IsTest
  static void shouldFallBackToTheOpportunity_WhenTheProposalHasNoApproval() {
    List<LOBA_PR_HistoricoAprovacao.Processo> deal = new List<LOBA_PR_HistoricoAprovacao.Processo>{
      twoStepsPending()
    };

    String history = LOBA_PR_HistoricoAprovacao.historyText(
      new List<LOBA_PR_HistoricoAprovacao.Processo>(),
      deal
    );
    String line = LOBA_PR_HistoricoAprovacao.summaryText(null, deal);

    Assert.isTrue(
      history.startsWith('A proposta não tem aprovação própria'),
      history
    );
    Assert.isTrue(
      line.startsWith('Aprovação (da oportunidade): em curso'),
      line
    );
  }

  @IsTest
  static void shouldSayThereIsNoHistory_WhenNeitherHasAnApproval() {
    Assert.areEqual(
      LOBA_PR_HistoricoAprovacao.NO_HISTORY,
      LOBA_PR_HistoricoAprovacao.historyText(null, null),
      'No history'
    );
    Assert.areEqual(
      LOBA_PR_HistoricoAprovacao.NO_HISTORY_LINE,
      LOBA_PR_HistoricoAprovacao.summaryText(
        new List<LOBA_PR_HistoricoAprovacao.Processo>(),
        new List<LOBA_PR_HistoricoAprovacao.Processo>()
      ),
      'No history, one line'
    );
  }

  @IsTest
  static void shouldOrderTheSteps_SubmissionThenDecisionsThenPending() {
    List<LOBA_PR_HistoricoAprovacao.Passo> steps = new List<LOBA_PR_HistoricoAprovacao.Passo>{
      step('Pending', 'CEO', 'Rui', SUBMITTED, null, true),
      step('Approved', 'Direcção', 'Ana', SUBMITTED, 'ok', false),
      step('Started', null, 'Ricardo', SUBMITTED, null, false),
      step('Approved', 'Antes', 'Eva', SUBMITTED.addMinutes(-5), null, false)
    };

    steps.sort();

    Assert.areEqual('Antes', steps[0].nome, 'Oldest first');
    Assert.areEqual(
      'Started',
      steps[1].estado,
      'The submission leads its second'
    );
    Assert.areEqual('Direcção', steps[2].nome, 'Then the decision');
    Assert.isTrue(steps[3].pendente, 'Pending last');
  }

  @IsTest
  static void shouldFindNoHistory_ForARecordThatWasNeverSubmitted() {
    Assert.isTrue(
      LOBA_PR_HistoricoAprovacao.processesOf(new Set<Id>()).isEmpty(),
      'Nothing asked'
    );
    Quote proposal = LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_ONE,
      '00000001',
      'Draft',
      1000,
      Datetime.now(),
      null,
      LOBA_PR_TestData.DEAL_ONE,
      'Negócio',
      false,
      null,
      'Cliente'
    );

    String history = LOBA_PR_HistoricoAprovacao.historyOfQuote(proposal);
    String line = LOBA_PR_HistoricoAprovacao.lineOfQuote(proposal);

    Assert.areEqual(
      LOBA_PR_HistoricoAprovacao.NO_HISTORY,
      history,
      'No history'
    );
    Assert.isTrue(line.contains('nunca foi submetida'), line);
  }
}
