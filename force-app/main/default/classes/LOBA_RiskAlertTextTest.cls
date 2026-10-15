/**
 * Tests for LOBA_RiskAlertText on in-memory facts, with a fixed reference day (15 October 2026).
 */
@IsTest
private class LOBA_RiskAlertTextTest {
  private static final Date TODAY = Date.newInstance(2026, 10, 15);
  private static final String NAME = 'Grande Real · Substituição de confeção';

  @IsTest
  static void shouldWriteSlideAlert_WhenNoActivityAndEmailsIgnored() {
    LOBA_OpportunityContext context = slideContext();

    LOBA_RiskAlertText.Message message = LOBA_RiskAlertText.build(
      context,
      risk(
        60,
        LOBA_RiskRules.SIGNAL_NO_ACTIVITY,
        LOBA_RiskRules.SIGNAL_IGNORED_EMAILS
      ),
      TODAY
    );

    Assert.areEqual('Oportunidade em risco (Alto, 60)', message.title, 'Title');
    Assert.areEqual(
      NAME +
        ' · 45 000 €\n' +
        '23 dias sem atividade; o decisor (Rui Matos) não abriu os 2 últimos emails. ' +
        'Sugiro contacto telefónico direto: prefere chamadas a emails. ' +
        'Comprou um produto da mesma família há 8 meses.',
      message.body,
      'The slide example'
    );
  }

  @IsTest
  static void shouldAskForDecisionMakerAndCloseDate_WhenThoseSignalsFire() {
    LOBA_OpportunityContext context = slideContext();
    context.decisionMaker = null;
    context.daysToClose = -5;
    context.purchases.clear();

    String body = LOBA_RiskAlertText.build(
        context,
        risk(
          30,
          LOBA_RiskRules.SIGNAL_CLOSE_DATE_PASSED,
          LOBA_RiskRules.SIGNAL_NO_DECISION_MAKER
        ),
        TODAY
      )
      .body;

    Assert.isTrue(
      body.contains(
        'A data de fecho passou há 5 dias; não há decisor identificado. ' +
        'Confirma ou atualiza a data de fecho. Identifica o decisor e regista-o na oportunidade.'
      ),
      body
    );
    Assert.isFalse(body.contains('Comprou'), 'No purchase sentence');
  }

  @IsTest
  static void shouldSuggestContact_WhenOnlyNoActivity() {
    String body = LOBA_RiskAlertText.build(
        slideContext(),
        risk(35, LOBA_RiskRules.SIGNAL_NO_ACTIVITY),
        TODAY
      )
      .body;

    Assert.isTrue(body.contains('Agenda um contacto esta semana.'), body);
  }

  @IsTest
  static void shouldFollowPreferredChannel_WhenEmailsIgnored() {
    Map<String, String> expected = new Map<String, String>{
      'WhatsApp' => 'Sugiro uma mensagem por WhatsApp: prefere WhatsApp a emails.',
      'Presencial' => 'Sugiro uma visita: prefere o contacto presencial a emails.',
      'Email' => 'Sugiro contacto telefónico direto: os emails não estão a resultar.'
    };
    for (String channel : expected.keySet()) {
      LOBA_OpportunityContext context = slideContext();
      context.decisionMaker.preferredChannel = channel;

      String body = LOBA_RiskAlertText.build(
          context,
          risk(25, LOBA_RiskRules.SIGNAL_IGNORED_EMAILS),
          TODAY
        )
        .body;

      Assert.isTrue(
        body.contains(expected.get(channel)),
        channel + ': ' + body
      );
    }
  }

  @IsTest
  static void shouldSayLastPurchase_WhenNoneIsSameFamily() {
    LOBA_OpportunityContext context = slideContext();
    context.purchases[0].sameFamily = false;
    context.purchases[0].closeDate = TODAY.addDays(-10);

    String body = LOBA_RiskAlertText.build(
        context,
        risk(35, LOBA_RiskRules.SIGNAL_NO_ACTIVITY),
        TODAY
      )
      .body;

    Assert.isTrue(body.endsWith('Última compra há menos de um mês.'), body);
  }

  @IsTest
  static void shouldStayWithinNotificationLimits_WhenNameIsVeryLong() {
    LOBA_OpportunityContext context = slideContext();
    context.name = 'x'.repeat(800);

    LOBA_RiskAlertText.Message message = LOBA_RiskAlertText.build(
      context,
      risk(
        60,
        LOBA_RiskRules.SIGNAL_NO_ACTIVITY,
        LOBA_RiskRules.SIGNAL_IGNORED_EMAILS
      ),
      TODAY
    );

    Assert.isTrue(
      message.title.length() <= LOBA_RiskAlertText.MAX_TITLE,
      'Title limit'
    );
    Assert.isTrue(
      message.body.length() <= LOBA_RiskAlertText.MAX_BODY,
      'Body limit'
    );
  }

  /** Grande Real on 15/10/2026: 45 000 €, 23 days quiet, Rui Matos prefers the phone, same family bought on 12/02. */
  private static LOBA_OpportunityContext slideContext() {
    LOBA_OpportunityContext context = new LOBA_OpportunityContext();
    context.name = NAME;
    context.amount = 45000;
    context.stage = 'Proposta';
    context.daysSinceLastActivity = 23;
    context.daysSinceCreated = 66;
    context.daysToClose = 36;
    context.decisionMaker = new LOBA_OpportunityContext.Person();
    context.decisionMaker.name = 'Rui Matos';
    context.decisionMaker.preferredChannel = 'Telefone';
    LOBA_OpportunityContext.Purchase purchase = new LOBA_OpportunityContext.Purchase();
    purchase.closeDate = TODAY.addDays(-245);
    purchase.sameFamily = true;
    context.purchases.add(purchase);
    return context;
  }

  private static LOBA_RiskScoringService.Result risk(
    Integer score,
    String signal
  ) {
    return risk(score, signal, null);
  }

  private static LOBA_RiskScoringService.Result risk(
    Integer score,
    String first,
    String second
  ) {
    LOBA_RiskScoringService.Result result = new LOBA_RiskScoringService.Result();
    result.score = score;
    result.level = score >= 60
      ? LOBA_RiskScoringService.LEVEL_HIGH
      : LOBA_RiskScoringService.LEVEL_MEDIUM;
    result.signals.add(first);
    if (second != null) {
      result.signals.add(second);
    }
    return result;
  }
}
