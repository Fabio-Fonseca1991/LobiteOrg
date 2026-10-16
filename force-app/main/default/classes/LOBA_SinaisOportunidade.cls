/**
 * Agent action "LOBA Sinais de oportunidade" (Passo 6): where the rep could create opportunities. His
 * establishments with Potencial A or B, no open LOBA deal and at least one signal (LOBA_SinaisConta), most
 * signals first, then Potencial A, then by name. Read-only.
 */
public with sharing class LOBA_SinaisOportunidade {
  @TestVisible
  private static final Integer DEFAULT_LIMIT = 10;
  private static final Integer MAX_LIMIT = 50;
  private static final Set<String> POTENTIALS = new Set<String>{ 'A', 'B' };

  /**
   * How many accounts to list.
   */
  public class Request {
    @InvocableVariable(
      label='Limite'
      description='Quantas contas mostrar (10 por omissão, máximo 50)'
    )
    public Integer limite;
  }

  /**
   * The accounts, one per line.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Lista'
      description='Contas com Potencial A ou B, sem oportunidade aberta e com sinais, uma por linha com os sinais'
    )
    public String lista;
    @InvocableVariable(
      label='Total'
      description='Quantas contas cumprem os critérios'
    )
    public Integer total;
  }

  /**
   * Lists the rep's accounts worth a new opportunity.
   * @param requests One request per call (the limit)
   * @return One response per request
   */
  @InvocableMethod(
    label='LOBA Sinais de oportunidade'
    description='Lista as contas do comercial com Potencial A ou B, sem oportunidade aberta e com sinais (contrato a acabar, época alta, janela de obras, cozinha antiga, apoio financeiro, ex-cliente): onde criar oportunidades.'
    category='LOBA'
  )
  public static List<Response> listar(List<Request> requests) {
    List<Candidate> candidates;
    String error;
    try {
      candidates = candidates(Date.today());
    } catch (QueryException e) {
      error = 'Não foi possível ler as contas: ' + e.getMessage();
    }
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      Response response = new Response();
      response.sucesso = error == null;
      response.erro = error;
      if (error == null) {
        response.total = candidates.size();
        response.lista = text(candidates, limitOf(request));
      }
      responses.add(response);
    }
    return responses;
  }

  private static List<Candidate> candidates(Date today) {
    List<Account> establishments = LOBA_AgentSelector.selectOwnedEstablishments(
      UserInfo.getUserId()
    );
    Set<Id> withOpenDeal = new Set<Id>();
    for (
      Opportunity open : LOBA_AgentSelector.selectOpenOpportunities(
        new Map<Id, Account>(establishments).keySet()
      )
    ) {
      withOpenDeal.add(open.AccountId);
    }
    List<Candidate> candidates = new List<Candidate>();
    for (Account establishment : establishments) {
      if (
        !POTENTIALS.contains(establishment.LOBA_Potencial__c) ||
        withOpenDeal.contains(establishment.Id)
      ) {
        continue;
      }
      List<String> signals = LOBA_SinaisConta.signals(establishment, today);
      if (!signals.isEmpty()) {
        candidates.add(new Candidate(establishment, signals));
      }
    }
    candidates.sort();
    return candidates;
  }

  private static String text(List<Candidate> candidates, Integer maxLines) {
    if (candidates.isEmpty()) {
      return 'Nenhuma conta com Potencial A ou B, sem oportunidade aberta e com sinais.';
    }
    List<String> lines = new List<String>{
      candidates.size() +
      (candidates.size() == 1 ? ' conta' : ' contas') +
      ' com Potencial A ou B, sem oportunidade aberta e com sinais:'
    };
    for (Integer i = 0; i < Math.min(maxLines, candidates.size()); i++) {
      Candidate candidate = candidates[i];
      lines.add(
        (i + 1) +
          '. ' +
          label(candidate.record) +
          ': ' +
          String.join(candidate.signals, '; ')
      );
    }
    if (candidates.size() > maxLines) {
      lines.add('… e mais ' + (candidates.size() - maxLines));
    }
    return String.join(lines, '\n');
  }

  /** E.g. "INATEL Albufeira (Hotel · 3 estrelas · Potencial A · Albufeira)". */
  private static String label(Account record) {
    List<String> parts = new List<String>();
    for (
      String part : new List<String>{
        LOBA_PicklistLabels.labelOf(
          Account.LOBA_Tipo_Estabelecimento__c,
          record.LOBA_Tipo_Estabelecimento__c
        ),
        LOBA_PicklistLabels.labelOf(
          Account.LOBA_Classificacao__c,
          record.LOBA_Classificacao__c
        ),
        'Potencial ' + record.LOBA_Potencial__c,
        record.BillingCity
      }
    ) {
      if (String.isNotBlank(part)) {
        parts.add(part);
      }
    }
    return record.Name + ' (' + String.join(parts, ' · ') + ')';
  }

  private static Integer limitOf(Request request) {
    Integer requested = request?.limite;
    if (requested == null || requested < 1) {
      return DEFAULT_LIMIT;
    }
    return Math.min(requested, MAX_LIMIT);
  }

  /**
   * An record and its signals, sorted by number of signals, then Potencial A first, then name.
   */
  private class Candidate implements Comparable {
    Account record;
    List<String> signals;

    Candidate(Account record, List<String> signals) {
      this.record = record;
      this.signals = signals;
    }

    /**
     * Orders by signals (most first), Potencial (A first) and name.
     * @param other Another Candidate
     * @return Negative when this one comes first
     */
    public Integer compareTo(Object other) {
      Candidate that = (Candidate) other;
      if (this.signals.size() != that.signals.size()) {
        return that.signals.size() - this.signals.size();
      }
      if (this.record.LOBA_Potencial__c != that.record.LOBA_Potencial__c) {
        return this.record.LOBA_Potencial__c == 'A' ? -1 : 1;
      }
      return this.record.Name.compareTo(that.record.Name);
    }
  }
}
