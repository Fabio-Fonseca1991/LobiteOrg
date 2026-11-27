/**
 * The parts of the process a client may not use, by name, in one place.
 *
 * This is the registry of EVERY capability name, for both agents: LOBA_Capacidade__mdt is shared by the Quotation
 * Manager (the ten below) and the Agente Comercial. A capability of either agent is added here (a constant and an
 * entry in ORDER and UNUSED), or LOBA_ConfigVerificar reports its record as one that switches nothing.
 *
 * A capability is switched off by one LOBA_Capacidade__mdt record (LOBA_Ativa__c unticked); without a record it is on,
 * which is how LOBA_Config.isOn reads it, so an org without records behaves as Lobite does. The names are the
 * records' DeveloperNames (any case). The Quotation Manager reads the list of the ones that are on
 * (LOBA_LerProposta.capacidades) and gates its tools on it; each action also refuses on its own, so a part that is
 * off never runs whatever the script does.
 *
 * | Name              | Off means                                                                      |
 * | Necessidades      | the needs are not validated or saved                                           |
 * | Produtos          | no products are proposed or saved                                              |
 * | Descontos         | no discount rule applies and no discount line shows                            |
 * | Ofertas           | no gift line is added                                                          |
 * | Plano_Pagamento   | the payment plan of a quote is not changed by the agent                        |
 * | Conta_Corrente    | no credit line shows and the balance does not change the payment plan          |
 * | Aprovacao         | the manager's approval is not asked or read                                    |
 * | Pdf               | no PDF is generated                                                            |
 * | Resumo_Reunioes   | the meetings summary is not saved                                              |
 * | Fase_Oportunidade | the deal's stage does not follow the quote                                     |
 *
 * The Agente Comercial's own capabilities are known by name but are not in the Quotation Manager's list (names() and
 * active() stay the ten above):
 *
 * | Apagar_Atividade  | «LOBA Apagar tarefa ou reunião» refuses: no task or meeting is deleted           |
 *
 * @example
 * String refusal = LOBA_Capacidades.refusal(LOBA_Capacidades.PDF); // null while the PDF is on
 */
public with sharing class LOBA_Capacidades {
  /** The needs of the deal are validated and saved. */
  public static final String NEEDS = 'Necessidades';
  /** Products are proposed from the needs and saved on the deal. */
  public static final String PRODUCTS = 'Produtos';
  /** The discount rules (loyalty, first purchase, multi-year contract) decide a quote's discount. */
  public static final String DISCOUNTS = 'Descontos';
  /** The chemical that goes with a Premium piece is added as a gift line. */
  public static final String GIFTS = 'Ofertas';
  /** The payment condition and term of a quote are set through the agent. */
  public static final String PAYMENT = 'Plano_Pagamento';
  /** The client's balance (conta corrente) is shown and counts in the payment plan. */
  public static final String CURRENT_ACCOUNT = 'Conta_Corrente';
  /** The manager approves quotes above the limits. */
  public static final String APPROVAL = 'Aprovacao';
  /** The quote is saved as a PDF. */
  public static final String PDF = 'Pdf';
  /** The summary of the meetings' notes is saved on the deal. */
  public static final String MEETINGS = 'Resumo_Reunioes';
  /** The deal's stage follows its quote. */
  public static final String STAGE = 'Fase_Oportunidade';

  /** The rep may ask the Agente Comercial to delete one of his tasks or meetings (LOBA_ApagarAtividade). */
  public static final String DELETE_ACTIVITY = 'Apagar_Atividade';

  /** The fixed order of the list the agent reads. */
  private static final List<String> ORDER = new List<String>{
    NEEDS,
    PRODUCTS,
    DISCOUNTS,
    GIFTS,
    PAYMENT,
    CURRENT_ACCOUNT,
    APPROVAL,
    PDF,
    MEETINGS,
    STAGE
  };
  /** The Agente Comercial's capabilities: known by name, left out of the list the Quotation Manager reads. */
  private static final List<String> SALES_ONLY = new List<String>{
    DELETE_ACTIVITY
  };
  /** What the organisation does not use, as the refusal says it. */
  private static final Map<String, String> UNUSED = new Map<String, String>{
    NEEDS => 'não usa a validação das necessidades',
    PRODUCTS => 'não usa a proposta de produtos',
    DISCOUNTS => 'não usa regras de desconto',
    GIFTS => 'não usa ofertas',
    PAYMENT => 'não usa planos de pagamento nas propostas',
    CURRENT_ACCOUNT => 'não usa a conta corrente',
    APPROVAL => 'não usa a aprovação de propostas',
    PDF => 'não usa o PDF da proposta',
    MEETINGS => 'não usa o resumo das reuniões',
    STAGE => 'não acompanha a fase da oportunidade pela proposta',
    DELETE_ACTIVITY => 'não permite apagar tarefas e reuniões pelo agente'
  };

  private LOBA_Capacidades() {
    // Static methods only.
  }

  /** The capabilities, in the fixed order of the list the agent reads. */
  public static List<String> names() {
    return new List<String>(ORDER);
  }

  /**
   * Whether one is a capability this class knows (case ignored): a record named otherwise would switch nothing.
   * @param name A LOBA_Capacidade__mdt DeveloperName
   * @return True for one of the names above
   */
  public static Boolean isKnown(String name) {
    return canonical(name) != null;
  }

  /**
   * Whether a capability is on in this org.
   * @param name One of the names above
   * @return False only when a record switches it off
   */
  public static Boolean isOn(String name) {
    return LOBA_Config.isOn(name);
  }

  /**
   * The capabilities that are on, as one text.
   * @return The names separated by ";", in the order of names(); empty when everything is off
   */
  public static String active() {
    List<String> enabled = new List<String>();
    for (String name : ORDER) {
      if (LOBA_Config.isOn(name)) {
        enabled.add(name);
      }
    }
    return String.join(enabled, ';');
  }

  /**
   * The sentence an action answers when its capability is off.
   * @param name One of the names above
   * @return «Esta organização não usa …», or null while the capability is on (or is not one of them)
   */
  public static String refusal(String name) {
    return !isKnown(name) || LOBA_Config.isOn(name)
      ? null
      : 'Esta organização ' + UNUSED.get(canonical(name)) + '.';
  }

  /** The name as this class spells it (any case in, constant out); null for an unknown one. */
  private static String canonical(String name) {
    List<String> known = new List<String>(ORDER);
    known.addAll(SALES_ONLY);
    for (String candidate : known) {
      if (candidate.equalsIgnoreCase(name)) {
        return candidate;
      }
    }
    return null;
  }
}
