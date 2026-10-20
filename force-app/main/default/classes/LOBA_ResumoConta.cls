/**
 * Agent action "LOBA Resumo da conta" (Passo 6, "Resumos e insights" of the Agente Comercial flow): everything
 * about one record the agent may say, as text. Profile, group, seasonality, signals, current supplier, open
 * deals with probability and risk, last interaction, purchases in the last 12 months, the INE regional reference
 * against Portugal, and what is missing. For an Entidade it also lists its establishments and their deals.
 * Finds the record by Id or name among those the rep can see. Read-only, user mode. The facts are loaded by
 * LOBA_ResumoContaFactos and written by LOBA_ResumoContaTexto.
 */
public with sharing class LOBA_ResumoConta {
  public static final String ERROR_BLANK = 'Indica a conta.';
  public static final String ERROR_NOT_FOUND = 'Conta não encontrada ou sem acesso: ';
  public static final String ERROR_SEVERAL = 'Há várias contas com esse nome. Qual delas?';

  /**
   * The record the rep asks about.
   */
  public class Request {
    @InvocableVariable(
      label='Conta'
      description='Id ou nome da conta (estabelecimento ou entidade)'
      required=true
    )
    public String conta;
  }

  /**
   * The summary, or why there is none.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(
      label='Erro'
      description='Mensagem para o comercial quando não há resumo'
    )
    public String erro;
    @InvocableVariable(
      label='Resumo'
      description='Factos da conta: perfil, grupo, sazonalidade, sinais, oportunidades abertas, última interação, compras e referência regional'
    )
    public String resumo;
    @InvocableVariable(
      label='Candidatos'
      description='Uma conta por linha quando o nome não é único'
    )
    public String candidatos;
    @InvocableVariable(label='Id da conta')
    public Id accountId;
    @InvocableVariable(
      label='Oportunidades'
      description='As oportunidades abertas da conta (até 5), que o painel mostra como cartões para as abrir'
    )
    public List<Opportunity> registos;
  }

  /**
   * Summarises each requested record.
   * @param requests Accounts by Id or name
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Resumo da conta'
    description='Devolve os factos de uma conta (do Salesforce, nada inventado): perfil e potencial, grupo, sazonalidade, sinais de oportunidade, oportunidades abertas com probabilidade e risco, última interação, compras e referência regional do INE.'
    category='LOBA'
  )
  public static List<Response> obter(List<Request> requests) {
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.conta);
    }
    Map<String, LOBA_Pesquisa.Matches> matches = LOBA_Pesquisa.accounts(terms);
    Set<Id> found = new Set<Id>();
    for (LOBA_Pesquisa.Matches match : matches.values()) {
      if (match.ids.size() == 1) {
        found.add(match.ids[0]);
      }
    }
    Map<Id, String> summaries = new Map<Id, String>();
    Map<Id, List<Opportunity>> cards = new Map<Id, List<Opportunity>>();
    String error;
    try {
      summaries = summaries(found, Date.today(), cards);
    } catch (QueryException e) {
      error = 'Não foi possível ler a conta: ' + e.getMessage();
    } catch (LOBA_OpportunityContextService.ContextException e) {
      error = 'Não foi possível ler a conta: ' + e.getMessage();
    }
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(
        respond(request.conta, matches.get(request.conta), summaries, error)
      );
      Response last = responses[responses.size() - 1];
      if (last.sucesso == true) {
        last.registos = cards.get(last.accountId);
      }
    }
    return responses;
  }

  private static Response respond(
    String term,
    LOBA_Pesquisa.Matches match,
    Map<Id, String> summaries,
    String error
  ) {
    Response response = new Response();
    response.sucesso = false;
    if (String.isBlank(term)) {
      response.erro = ERROR_BLANK;
    } else if (match == null || match.ids.isEmpty()) {
      response.erro = ERROR_NOT_FOUND + term.trim() + '.';
    } else if (match.ids.size() > 1) {
      response.erro = ERROR_SEVERAL;
      response.candidatos = String.join(match.labels, '\n');
    } else if (error != null) {
      response.erro = error;
    } else if (!summaries.containsKey(match.ids[0])) {
      response.erro = ERROR_NOT_FOUND + term.trim() + '.';
    } else {
      response.sucesso = true;
      response.accountId = match.ids[0];
      response.resumo = summaries.get(match.ids[0]);
    }
    return response;
  }

  // ─── Building ────────────────────────────────────────────────────────

  private static Map<Id, String> summaries(
    Set<Id> accountIds,
    Date today,
    Map<Id, List<Opportunity>> cards
  ) {
    Map<Id, String> summaries = new Map<Id, String>();
    if (accountIds.isEmpty()) {
      return summaries;
    }
    LOBA_ResumoContaFactos facts = new LOBA_ResumoContaFactos(
      accountIds,
      today
    );
    for (Account record : facts.accounts) {
      summaries.put(
        record.Id,
        LOBA_ResumoContaTexto.summary(record, facts, today)
      );
      cards.put(record.Id, cardsOf(record, facts));
    }
    return summaries;
  }

  /** The open deals the summary lists (the account's and its establishments'), for their cards. */
  private static List<Opportunity> cardsOf(
    Account record,
    LOBA_ResumoContaFactos facts
  ) {
    List<Id> accountIds = new List<Id>{ record.Id };
    for (
      Account child : facts.childrenByParent.get(record.Id) ??
        new List<Account>()
    ) {
      accountIds.add(child.Id);
    }
    List<Opportunity> deals = new List<Opportunity>();
    for (Id accountId : accountIds) {
      for (
        Id dealId : facts.openDealIdsByAccount.get(accountId) ?? new List<Id>()
      ) {
        if (facts.dealCardById.containsKey(dealId)) {
          deals.add(facts.dealCardById.get(dealId));
        }
      }
    }
    return LOBA_Cartoes.fromRecords(deals);
  }
}
