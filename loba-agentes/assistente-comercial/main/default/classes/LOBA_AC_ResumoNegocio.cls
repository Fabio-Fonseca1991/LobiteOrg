/**
 * Agent action "LOBA AC Resumo do negócio": one deal in a few lines, from its standard records only. Stage and days in
 * it, value (the field named in LOBA_Config_Org__mdt Campo_Valor), close date, the stage's probability, next step; the
 * people (the decision-maker is the contact role named in Papel_Decisor); the last contact and the next one booked
 * (tasks and events); the last client email; the synced proposal (Quote); and what is missing ("Falta: …"), so the rep
 * knows what to fix before the next call. Read-only, user mode. No risk score here: that is Phase 2.
 *
 * @example
 * "Resume-me o negócio Portal de clientes" → oportunidade "Portal de clientes"
 * "Resume esta oportunidade" (on the deal's page) → oportunidade = the page's record Id
 */
public with sharing class LOBA_AC_ResumoNegocio {
  /** Days without contact after which the summary flags the deal. */
  @TestVisible
  private static final Integer STALE_DAYS = 14;
  private static final Integer MAX_PEOPLE = 6;

  /**
   * Which deal.
   */
  public class Request {
    @InvocableVariable(
      label='Oportunidade'
      required=true
      description='Nome ou Id da oportunidade (ou o Id do registo aberto na página: oportunidade, conta ou proposta)'
    )
    public String oportunidade;
  }

  /**
   * The summary.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Candidatas'
      description='Quando o nome serve a várias oportunidades: uma por linha, para o comercial escolher'
    )
    public String candidatas;
    @InvocableVariable(
      label='Resumo'
      description='O negócio em poucas linhas: fase, valor, fecho, pessoas, último e próximo contacto, último email, proposta e o que falta'
    )
    public String resumo;
    @InvocableVariable(
      label='Oportunidade'
      description='A oportunidade, para o painel a mostrar como cartão'
    )
    public List<Opportunity> registos;
  }

  /**
   * Summarises each deal asked for.
   * @param requests The deals
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA AC Resumo do negócio'
    description='Resume uma oportunidade: fase, valor, fecho, decisor e pessoas, último e próximo contacto, último email do cliente, proposta e o que falta.'
    category='LOBA'
  )
  public static List<Response> resumir(List<Request> requests) {
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.oportunidade);
    }
    Map<String, LOBA_AC_Pesquisa.Matches> found = LOBA_AC_Pesquisa.opportunitiesOrPage(
      terms
    );
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      Response response = new Response();
      response.sucesso = false;
      LOBA_AC_Pesquisa.Matches matches = found.get(request.oportunidade);
      if (matches == null || matches.ids.isEmpty()) {
        response.erro =
          'Não encontrei nenhuma oportunidade aberta com "' +
          request.oportunidade +
          '".';
      } else if (matches.ids.size() > 1) {
        response.erro = 'Há várias oportunidades com esse nome. Qual delas?';
        response.candidatas = String.join(matches.labels, '\n');
      } else {
        try {
          summarise(matches.ids[0], response, LOBA_AC_DataHora.today());
        } catch (QueryException e) {
          response.erro =
            'Não foi possível ler a oportunidade: ' + e.getMessage();
        }
      }
      responses.add(response);
    }
    return responses;
  }

  private static void summarise(Id dealId, Response response, Date today) {
    List<LOBA_AC_CamposExtra.Extra> extras = LOBA_AC_CamposExtra.resolve(
      'Opportunity',
      LOBA_AC_Config.EXTRA_FIELDS_OPPORTUNITY
    );
    Opportunity deal = selectDeal(dealId, extras);
    if (deal == null) {
      response.erro = 'Não tens acesso a esta oportunidade.';
      return;
    }
    List<String> lines = new List<String>();
    List<String> missing = new List<String>();
    Decimal value = LOBA_AC_Config.value(deal);

    lines.add(
      deal.Name +
        ' · ' +
        (deal.Account?.Name ?? 'sem conta') +
        (recordTypeName(deal) == null ? '' : ' · ' + recordTypeName(deal))
    );
    String stage = 'Fase ' + deal.StageName;
    if (deal.LastStageChangeDate != null) {
      stage +=
        ' há ' +
        LOBA_AC_DataHora.localDay(deal.LastStageChangeDate).daysBetween(today) +
        ' dias';
    }
    lines.add(
      stage +
        ' · ' +
        (LOBA_AC_OpportunityContextFormatter.formatMoney(value) ??
          'valor sem dados') +
        ' · fecho ' +
        LOBA_AC_OpportunityContextFormatter.formatDate(deal.CloseDate) +
        (deal.CloseDate < today ? ' (atrasada)' : '') +
        (deal.Probability == null
          ? ''
          : ' · prob. da fase ' + deal.Probability.intValue() + ' %')
    );
    if (value == null) {
      missing.add('valor');
    }
    if (deal.CloseDate < today) {
      missing.add('nova data de fecho');
    }
    if (String.isNotBlank(deal.NextStep)) {
      lines.add('Próximo passo: ' + deal.NextStep);
    } else {
      missing.add('próximo passo');
    }

    people(deal, lines, missing);
    activity(deal.Id, today, lines, missing);
    lastEmail(deal.Id, lines);
    proposal(deal, lines);
    // The org's own extra fields (LOBA_Config_Org__mdt Campos_Extra_Oportunidade), when it names any.
    lines.addAll(LOBA_AC_CamposExtra.lines(deal, extras));

    if (!missing.isEmpty()) {
      lines.add('Falta: ' + String.join(missing, ', ') + '.');
    }
    response.sucesso = true;
    response.resumo = String.join(lines, '\n');
    response.registos = LOBA_AC_Cartoes.fromRecords(
      new List<Opportunity>{ deal }
    );
  }

  /** An org whose opportunities have no record types has no RecordType relationship to select or compile against. */
  private static final Boolean HAS_RECORD_TYPES = Opportunity.SObjectType.getDescribe()
    .fields.getMap()
    .containsKey('recordtypeid');

  private static String recordTypeName(Opportunity deal) {
    if (!HAS_RECORD_TYPES) {
      return null;
    }
    SObject recordType = deal.getSObject('RecordType');
    return recordType == null ? null : (String) recordType.get('Name');
  }

  /**
   * The deal with the value field the config names (dynamic, so the field is the org's own; LOBA_AC_CampoValor checks
   * it against the schema, so a wrong record reads Amount instead of breaking the query), and the configured extra
   * fields the user can read (LOBA_AC_CamposExtra).
   */
  private static Opportunity selectDeal(
    Id dealId,
    List<LOBA_AC_CamposExtra.Extra> extras
  ) {
    List<String> fields = new List<String>{
      'Id',
      'Name',
      'StageName',
      'CloseDate',
      'Probability',
      'NextStep',
      'LastStageChangeDate',
      'AccountId',
      'Account.Name',
      'Owner.Name',
      'SyncedQuoteId',
      'SyncedQuote.Name',
      'SyncedQuote.Status',
      'SyncedQuote.GrandTotal',
      'SyncedQuote.ExpirationDate'
    };
    if (HAS_RECORD_TYPES) {
      fields.add('RecordType.Name');
    }
    List<Opportunity> rows = Database.queryWithBinds(
      'SELECT ' +
        String.join(
          LOBA_AC_CamposExtra.withExtras(
            LOBA_AC_CampoValor.selectFields(fields),
            extras
          ),
          ', '
        ) +
        ' FROM Opportunity WHERE Id = :dealId LIMIT 1',
      new Map<String, Object>{ 'dealId' => dealId },
      AccessLevel.USER_MODE
    );
    return rows.isEmpty() ? null : rows[0];
  }

  /** "Decisor: Ana Lopes (CFO)" and the other roles; flags a missing decision-maker. */
  private static void people(
    Opportunity deal,
    List<String> lines,
    List<String> missing
  ) {
    String decisionRole = LOBA_AC_Config.get(
      LOBA_AC_Config.DECISION_MAKER_ROLE
    );
    List<String> decisionMakers = new List<String>();
    List<String> others = new List<String>();
    for (OpportunityContactRole role : [
      SELECT Role, IsPrimary, Contact.Name, Contact.Title
      FROM OpportunityContactRole
      WHERE OpportunityId = :deal.Id
      WITH USER_MODE
      ORDER BY IsPrimary DESC, CreatedDate
      LIMIT :MAX_PEOPLE
    ]) {
      String who =
        role.Contact.Name +
        (String.isBlank(role.Contact.Title)
          ? ''
          : ' (' + role.Contact.Title + ')');
      if (role.Role == decisionRole) {
        decisionMakers.add(who);
      } else {
        others.add(
          who +
          (String.isBlank(role.Role)
            ? ''
            : ', ' +
              LOBA_AC_PicklistLabels.labelOf(
                OpportunityContactRole.Role,
                role.Role
              ))
        );
      }
    }
    if (decisionMakers.isEmpty()) {
      missing.add('decisor (papel «' + decisionRole + '»)');
    } else {
      lines.add('Decisor: ' + String.join(decisionMakers, '; '));
    }
    if (!others.isEmpty()) {
      lines.add('Outras pessoas: ' + String.join(others, '; '));
    }
  }

  /** The last contact done and the next one booked (tasks and events of the deal). */
  private static void activity(
    Id dealId,
    Date today,
    List<String> lines,
    List<String> missing
  ) {
    Date lastDay;
    String last;
    Date nextDay;
    String next;
    for (Task item : [
      SELECT Subject, ActivityDate, IsClosed, CompletedDateTime, Status
      FROM Task
      WHERE WhatId = :dealId
      WITH USER_MODE
      ORDER BY ActivityDate DESC NULLS LAST
      LIMIT 50
    ]) {
      Date day = item.IsClosed && item.CompletedDateTime != null
        ? LOBA_AC_DataHora.localDay(item.CompletedDateTime)
        : item.ActivityDate;
      if (day == null) {
        continue;
      }
      if (item.IsClosed && day <= today && (lastDay == null || day > lastDay)) {
        lastDay = day;
        last = item.Subject;
      } else if (
        !item.IsClosed &&
        day >= today &&
        (nextDay == null ||
        day < nextDay)
      ) {
        nextDay = day;
        next = item.Subject;
      }
    }
    for (Event item : [
      SELECT Subject, StartDateTime
      FROM Event
      WHERE WhatId = :dealId
      WITH USER_MODE
      ORDER BY StartDateTime DESC
      LIMIT 50
    ]) {
      if (item.StartDateTime == null) {
        continue;
      }
      Date day = LOBA_AC_DataHora.localDay(item.StartDateTime);
      if (
        item.StartDateTime <= Datetime.now() &&
        (lastDay == null ||
        day > lastDay)
      ) {
        lastDay = day;
        last = item.Subject;
      } else if (
        item.StartDateTime > Datetime.now() &&
        (nextDay == null ||
        day < nextDay)
      ) {
        nextDay = day;
        next =
          item.Subject +
          ' às ' +
          LOBA_AC_DataHora.localTime(item.StartDateTime);
      }
    }
    if (lastDay == null) {
      lines.add('Último contacto: nenhum registado');
      missing.add('um primeiro contacto');
    } else {
      Integer days = lastDay.daysBetween(today);
      lines.add(
        'Último contacto: ' +
          last +
          ', ' +
          LOBA_AC_OpportunityContextFormatter.formatDate(lastDay) +
          ' (há ' +
          days +
          (days == 1 ? ' dia)' : ' dias)')
      );
      if (days > STALE_DAYS) {
        missing.add('contacto recente (mais de ' + STALE_DAYS + ' dias)');
      }
    }
    if (nextDay == null) {
      missing.add('próximo contacto marcado');
    } else {
      lines.add(
        'Próximo contacto: ' +
          next +
          ', ' +
          LOBA_AC_DataHora.weekdayName(nextDay) +
          ' ' +
          LOBA_AC_OpportunityContextFormatter.formatDate(nextDay)
      );
    }
  }

  /** The last email received from the client on this deal, and whether it was answered. */
  private static void lastEmail(Id dealId, List<String> lines) {
    List<EmailMessage> emails = [
      SELECT Subject, MessageDate, FromName, Status
      FROM EmailMessage
      WHERE RelatedToId = :dealId AND Incoming = TRUE
      WITH USER_MODE
      ORDER BY MessageDate DESC
      LIMIT 1
    ];
    if (emails.isEmpty()) {
      return;
    }
    EmailMessage email = emails[0];
    lines.add(
      'Último email do cliente: «' +
        email.Subject +
        '», de ' +
        email.FromName +
        ', ' +
        LOBA_AC_OpportunityContextFormatter.formatDate(
          LOBA_AC_DataHora.localDay(email.MessageDate)
        ) +
        (email.Status == '2' ? ' (respondido)' : ' (por responder)')
    );
  }

  /** The synced proposal: name, status, total and validity. */
  private static void proposal(Opportunity deal, List<String> lines) {
    if (deal.SyncedQuoteId == null) {
      return;
    }
    lines.add(
      'Proposta: ' +
        deal.SyncedQuote.Name +
        ' · ' +
        LOBA_AC_PicklistLabels.labelOf(Quote.Status, deal.SyncedQuote.Status) +
        (deal.SyncedQuote.GrandTotal == null
          ? ''
          : ' · ' +
            LOBA_AC_OpportunityContextFormatter.formatMoney(
              deal.SyncedQuote.GrandTotal
            )) +
        (deal.SyncedQuote.ExpirationDate == null
          ? ''
          : ' · válida até ' +
            LOBA_AC_OpportunityContextFormatter.formatDate(
              deal.SyncedQuote.ExpirationDate
            ))
    );
  }
}
