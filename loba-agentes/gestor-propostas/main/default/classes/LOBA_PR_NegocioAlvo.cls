/**
 * The deal a write is about, and whether it may be written. Every action that creates or changes a proposal, moves the
 * deal's stage or touches its vehicles starts here: it finds the deal from the rep's words or from the record open on his
 * page, reads it in user mode with what the guards need, and answers three questions in plain pt-PT sentences: is the deal
 * closed (the product writes nothing on a closed deal), does it take proposals (from the org's own settings only), and
 * whose is it.
 *
 * The search is LOBA_AC_Pesquisa's (without case or accents, the words in any order, candidates when the name is not
 * unique) plus the proposal number («nº 17»), which LOBA_PR_PropostaLeitura resolves. No client's record type, stage or
 * status is named here: the lists come from LOBA_AC_Config.QUOTE_RECORD_TYPES and LOBA_AC_Config.QUOTE_STAGES, and a blank
 * key means no restriction.
 *
 * @example
 * LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find('Frota Atlântico', pageRecordId);
 * String why = alvo.negocio == null ? alvo.erro : LOBA_PR_NegocioAlvo.closedReason(alvo.negocio);
 */
public with sharing class LOBA_PR_NegocioAlvo {
  private static final Pattern QUOTE_NUMBER = Pattern.compile(
    '^(?:n[ºo.]?\\s*)?(\\d{1,8})$'
  );
  /** What every deal read carries; the record type fields (when the org has them) and the value field follow. */
  private static final List<String> FIELDS = new List<String>{
    'Id',
    'Name',
    'StageName',
    'IsClosed',
    'IsWon',
    'Pricebook2Id',
    'Pricebook2.Name',
    'AccountId',
    'Account.Name',
    'OwnerId',
    'Owner.Name',
    'SystemModstamp'
  };
  private static final List<String> RECORD_TYPE_FIELDS = new List<String>{
    'RecordTypeId',
    'RecordType.DeveloperName',
    'RecordType.Name'
  };

  /** The deal found, or why not. */
  public class Alvo {
    /** The deal, read in user mode; null when none or when the candidates must be chosen first. */
    public Opportunity negocio;
    /** Why there is no deal, in pt-PT; null when the deal was found. */
    public String erro;
    /** One deal per line when the words fit several; empty otherwise. */
    public String candidatos = '';
  }

  private LOBA_PR_NegocioAlvo() {
    // Static methods only.
  }

  /**
   * Finds the deal a write is about. The words may be a deal's Id, a quote's Id or number, an account's Id, or words of a
   * deal's or account's name; the page record (a deal, or a quote or an account that leads to one deal) answers when the
   * words are blank or find nothing. A name finds open deals; an Id also finds a closed one.
   * @param termo What the rep said; may be blank when a page record is given
   * @param registoAberto The record open on the rep's page; may be null
   * @return The deal, or the reason in pt-PT, or the candidates one per line
   */
  public static Alvo find(String termo, Id registoAberto) {
    Alvo alvo = new Alvo();
    String text = (termo ?? '').trim();
    Id page = registoAberto == null
      ? null
      : LOBA_AC_Pesquisa.recordId(String.valueOf(registoAberto));
    if (text == '' && page == null) {
      alvo.erro = System.Label.LOBA_PR_NegocioAlvo_Indicar;
      return alvo;
    }
    LOBA_AC_Pesquisa.Matches matches = text == ''
      ? new LOBA_AC_Pesquisa.Matches()
      : byWords(text);
    if (matches.ids.isEmpty() && page != null) {
      String pageText = String.valueOf(page);
      matches = LOBA_AC_Pesquisa.opportunitiesOrPage(
          new List<String>{ pageText }
        )
        .get(pageText);
    }
    if (matches == null || matches.ids.isEmpty()) {
      alvo.erro = text == ''
        ? System.Label.LOBA_PR_NegocioAlvo_SemNegocioNaPagina
        : String.format(
            System.Label.LOBA_PR_NegocioAlvo_NaoEncontrado,
            new List<String>{ text }
          );
      return alvo;
    }
    if (matches.ids.size() > 1) {
      alvo.erro = System.Label.LOBA_PR_NegocioAlvo_Varios;
      alvo.candidatos = String.join(matches.labels, '\n');
      return alvo;
    }
    alvo.negocio = read(matches.ids[0]);
    if (alvo.negocio == null) {
      alvo.erro = String.format(
        System.Label.LOBA_PR_NegocioAlvo_NaoEncontrado,
        new List<String>{ text == '' ? String.valueOf(page) : text }
      );
    }
    return alvo;
  }

  /**
   * Why a closed deal may not be written.
   * @param deal A deal read by find
   * @return Null for an open deal; else the sentence naming the deal and its stage
   */
  public static String closedReason(Opportunity deal) {
    if (deal == null || deal.IsClosed != true) {
      return null;
    }
    return String.format(
      System.Label.LOBA_PR_Geral_NegocioFechado,
      new List<String>{
        deal.Name,
        LOBA_AC_PicklistLabels.labelOf(Opportunity.StageName, deal.StageName)
      }
    );
  }

  /**
   * Why a deal does not take proposals, from the org's settings only: its record type is not in
   * LOBA_AC_Config.QUOTE_RECORD_TYPES, or its stage is not in LOBA_AC_Config.QUOTE_STAGES (a blank key allows everything;
   * an org without record types is never refused by type). The record type is told first when both are wrong.
   * @param deal A deal read by find
   * @return Null when the deal takes proposals; else the sentence naming what the org allows and what this deal is
   */
  public static String quoteReason(Opportunity deal) {
    List<String> type = typeOf(deal);
    return quoteReason(deal, type[0], type[1]);
  }

  /**
   * quoteReason with the record type's names given (a test in an org without record types cannot create such a deal).
   * @param deal The deal
   * @param typeName The record type's name; may be null
   * @param typeDeveloperName The record type's DeveloperName; may be null
   * @return As quoteReason(deal)
   */
  @TestVisible
  private static String quoteReason(
    Opportunity deal,
    String typeName,
    String typeDeveloperName
  ) {
    List<String> types = LOBA_AC_Config.getList(
      LOBA_AC_Config.QUOTE_RECORD_TYPES
    );
    if (!typeAllowed(types, typeName, typeDeveloperName)) {
      return String.format(
        System.Label.LOBA_PR_NegocioAlvo_TipoNaoAceita,
        new List<String>{ joinOr(types), typeName ?? typeDeveloperName }
      );
    }
    List<String> stages = LOBA_AC_Config.getList(LOBA_AC_Config.QUOTE_STAGES);
    if (stageAllowed(stages, deal)) {
      return null;
    }
    return String.format(
      stages.size() == 1
        ? System.Label.LOBA_PR_NegocioAlvo_EtapaUnicaNaoAceita
        : System.Label.LOBA_PR_NegocioAlvo_EtapaNaoAceita,
      new List<String>{
        joinOr(stages),
        LOBA_AC_PicklistLabels.labelOf(Opportunity.StageName, deal.StageName)
      }
    );
  }

  /**
   * Whether the deal's stage is the only thing that keeps it from taking a proposal: the deal is open, its record type is
   * allowed and the stages are restricted to others. An action then offers to move the deal to stageToPropose.
   * @param deal A deal read by find
   * @return True when only the stage blocks
   */
  public static Boolean onlyStageBlocks(Opportunity deal) {
    List<String> type = typeOf(deal);
    return onlyStageBlocks(deal, type[0], type[1]);
  }

  /** onlyStageBlocks with the record type's names given (see quoteReason). */
  @TestVisible
  private static Boolean onlyStageBlocks(
    Opportunity deal,
    String typeName,
    String typeDeveloperName
  ) {
    return deal != null &&
      deal.IsClosed != true &&
      typeAllowed(
        LOBA_AC_Config.getList(LOBA_AC_Config.QUOTE_RECORD_TYPES),
        typeName,
        typeDeveloperName
      ) &&
      !stageAllowed(LOBA_AC_Config.getList(LOBA_AC_Config.QUOTE_STAGES), deal);
  }

  /**
   * The stage to offer when only the stage keeps the deal from taking a proposal.
   * @param deal A deal read by find
   * @return The first stage of LOBA_AC_Config.QUOTE_STAGES (API value); null when the stage is not the only obstacle
   */
  public static String stageToPropose(Opportunity deal) {
    return onlyStageBlocks(deal)
      ? LOBA_AC_Config.getList(LOBA_AC_Config.QUOTE_STAGES)[0]
      : null;
  }

  /**
   * A short sentence for a preview when the deal is somebody else's.
   * @param deal A deal read by find
   * @return Null when the deal is the running user's; else «Este negócio é de X.»
   */
  public static String ownerNote(Opportunity deal) {
    if (deal == null || deal.OwnerId == UserInfo.getUserId()) {
      return null;
    }
    Object owner = deal.getPopulatedFieldsAsMap().get('Owner');
    String name = owner instanceof SObject
      ? (String) ((SObject) owner).get('Name')
      : null;
    return String.isBlank(name)
      ? System.Label.LOBA_PR_NegocioAlvo_DeOutroSemNome
      : String.format(
          System.Label.LOBA_PR_NegocioAlvo_DeOutro,
          new List<String>{ name }
        );
  }

  // ─── Search and read ─────────────────────────────────────────────────

  /** A proposal number finds its deal; anything else is searched as a deal, account or Id. */
  private static LOBA_AC_Pesquisa.Matches byWords(String text) {
    Matcher digits = QUOTE_NUMBER.matcher(LOBA_AC_Pesquisa.plain(text));
    if (digits.matches()) {
      LOBA_PR_PropostaLeitura.Encontrada quote = LOBA_PR_PropostaLeitura.find(
        text,
        null
      );
      if (quote.proposta != null) {
        LOBA_AC_Pesquisa.Matches byQuote = new LOBA_AC_Pesquisa.Matches();
        byQuote.ids.add(quote.proposta.OpportunityId);
        byQuote.labels.add(quote.proposta.Opportunity?.Name);
        return byQuote;
      }
    }
    return LOBA_AC_Pesquisa.opportunitiesOrPage(new List<String>{ text })
      .get(text) ?? new LOBA_AC_Pesquisa.Matches();
  }

  /** The deal in user mode with the fields the guards read; null when gone or not visible. */
  private static Opportunity read(Id dealId) {
    List<String> fields = new List<String>(FIELDS);
    if (
      Schema.SObjectType.Opportunity.fields.getMap().containsKey('recordtypeid')
    ) {
      fields.addAll(RECORD_TYPE_FIELDS);
    }
    List<Opportunity> rows;
    try {
      rows = (List<Opportunity>) Database.queryWithBinds(
        'SELECT ' +
          String.join(LOBA_AC_CampoValor.selectFields(fields), ', ') +
          ' FROM Opportunity WHERE Id = :dealId LIMIT 1',
        new Map<String, Object>{ 'dealId' => dealId },
        AccessLevel.USER_MODE
      );
    } catch (QueryException e) {
      return null;
    }
    return rows.isEmpty() ? null : rows[0];
  }

  // ─── Rules ───────────────────────────────────────────────────────────

  /** The record type's Name and DeveloperName when the deal carries them; nulls otherwise. */
  private static List<String> typeOf(Opportunity deal) {
    Object type = deal?.getPopulatedFieldsAsMap().get('RecordType');
    if (type instanceof SObject) {
      SObject record = (SObject) type;
      return new List<String>{
        (String) record.get('Name'),
        (String) record.get('DeveloperName')
      };
    }
    return new List<String>{ null, null };
  }

  /** True when no types are set, the deal's type is unknown, or its name or DeveloperName is listed. */
  private static Boolean typeAllowed(
    List<String> types,
    String typeName,
    String typeDeveloperName
  ) {
    if (types.isEmpty() || (typeName == null && typeDeveloperName == null)) {
      return true;
    }
    for (String type : types) {
      String wanted = LOBA_AC_Pesquisa.plain(type);
      if (
        wanted == LOBA_AC_Pesquisa.plain(typeName) ||
        wanted == LOBA_AC_Pesquisa.plain(typeDeveloperName)
      ) {
        return true;
      }
    }
    return false;
  }

  /** True when no stages are set or the deal's stage (value or label) is listed. */
  private static Boolean stageAllowed(List<String> stages, Opportunity deal) {
    if (stages.isEmpty()) {
      return true;
    }
    String stage = LOBA_AC_Pesquisa.plain(deal?.StageName);
    String label = LOBA_AC_Pesquisa.plain(
      LOBA_AC_PicklistLabels.labelOf(Opportunity.StageName, deal?.StageName)
    );
    for (String listed : stages) {
      String wanted = LOBA_AC_Pesquisa.plain(listed);
      if (wanted == stage || wanted == label) {
        return true;
      }
    }
    return false;
  }

  /** «A, B ou C»: the last two joined by the label, the others by commas. */
  private static String joinOr(List<String> values) {
    if (values.size() < 2) {
      return String.join(values, '');
    }
    List<String> head = new List<String>();
    for (Integer i = 0; i < values.size() - 1; i++) {
      head.add(values[i]);
    }
    return String.format(
      System.Label.LOBA_PR_NegocioAlvo_Ou,
      new List<String>{ String.join(head, ', '), values[values.size() - 1] }
    );
  }
}
