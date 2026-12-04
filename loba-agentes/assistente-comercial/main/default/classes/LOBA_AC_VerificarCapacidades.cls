/**
 * What the proposals agent can do in this org with the settings it has: one line per capability, «sim» or «não», with the
 * setting or the permission that decides it. It is the second half of the self-check (LOBA_AC_VerificarConfig): that one
 * says what is wrong with the settings, this one says what follows from them, so an administrator reads in one place
 * why the agent does not offer something.
 *
 * Nothing here is a rule of a client: a capability is off when its key is blank (the org does not have it), when its
 * switch is off, or when the person running the check lacks the object permission the action needs (describe, for the
 * running user, because that is the user whose actions would refuse). Field access is LOBA_AC_VerificarCampos's.
 *
 * @example
 * "Gerar o PDF da proposta: não (a chave Pagina_Pdf_Proposta está vazia)."
 * "Mostrar o stock no catálogo: sim (Campo_Stock_Produto = ViaturasEmStock__c)."
 */
public with sharing class LOBA_AC_VerificarCapacidades {
  private LOBA_AC_VerificarCapacidades() {
    // Static methods only.
  }

  /**
   * The capabilities of the proposals agent in this org, for the running user.
   * @return The title and one line per capability, in the order of a proposal's life
   */
  public static List<String> lines() {
    Schema.DescribeSObjectResult proposals = Schema.SObjectType.Quote;
    Schema.DescribeSObjectResult items = Schema.SObjectType.QuoteLineItem;
    Boolean changesLines =
      items.isCreateable() &&
      items.isUpdateable() &&
      items.isDeletable();
    List<String> result = new List<String>{
      System.Label.LOBA_AC_Capacidades_Titulo,
      byAccess(
        System.Label.LOBA_AC_Capacidades_Ler,
        proposals.isAccessible(),
        proposals
      ),
      byAccess(
        System.Label.LOBA_AC_Capacidades_Criar,
        proposals.isCreateable() && items.isCreateable(),
        proposals.isCreateable() ? items : proposals
      ),
      byAccess(
        System.Label.LOBA_AC_Capacidades_Alterar,
        proposals.isUpdateable() && changesLines,
        proposals.isUpdateable() ? items : proposals
      ),
      value(
        System.Label.LOBA_AC_Capacidades_Tipos,
        LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_RECORD_TYPES),
        System.Label.LOBA_AC_Capacidades_Todos
      ),
      value(
        System.Label.LOBA_AC_Capacidades_Etapas,
        LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STAGES),
        System.Label.LOBA_AC_Capacidades_Todas
      ),
      value(
        System.Label.LOBA_AC_Capacidades_Editaveis,
        String.join(new List<String>(LOBA_AC_Config.editableStatuses()), ';'),
        ''
      ),
      byKey(
        System.Label.LOBA_AC_Capacidades_Condicoes,
        LOBA_AC_Config.QUOTE_CONDITION_FIELDS
      ),
      byKey(
        System.Label.LOBA_AC_Capacidades_Desconto,
        LOBA_AC_Config.QUOTE_DISCOUNT_FIELD
      ),
      byKey(
        System.Label.LOBA_AC_Capacidades_Stock,
        LOBA_AC_Config.PRODUCT_STOCK_FIELD
      ),
      byAccess(
        System.Label.LOBA_AC_Capacidades_Aprovacao,
        proposals.isAccessible(),
        proposals
      ),
      byKey(
        System.Label.LOBA_AC_Capacidades_PrecisaAprovacao,
        LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD
      ),
      byKey(
        System.Label.LOBA_AC_Capacidades_Falta,
        LOBA_AC_Config.QUOTE_MISSING_FIELD
      ),
      byAccess(
        System.Label.LOBA_AC_Capacidades_Decidir,
        proposals.isAccessible(),
        proposals
      ),
      byAccess(
        System.Label.LOBA_AC_Capacidades_Estado,
        proposals.isUpdateable(),
        proposals
      ),
      byKey(
        System.Label.LOBA_AC_Capacidades_Recusa,
        LOBA_AC_Config.QUOTE_REFUSAL_FIELDS
      ),
      byKey(
        System.Label.LOBA_AC_Capacidades_AposApresentar,
        LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING
      ),
      byAccess(
        System.Label.LOBA_AC_Capacidades_PdfMostrar,
        Schema.SObjectType.QuoteDocument.isAccessible(),
        Schema.SObjectType.QuoteDocument
      ),
      pdf(),
      byAccess(
        System.Label.LOBA_AC_Capacidades_Negocio,
        Schema.SObjectType.Opportunity.isUpdateable(),
        Schema.SObjectType.Opportunity
      ),
      byKey(
        System.Label.LOBA_AC_Capacidades_NegocioCampos,
        LOBA_AC_Config.DEAL_WRITE_FIELDS
      ),
      byKey(System.Label.LOBA_AC_Capacidades_Perda, LOBA_AC_Config.LOSS_FIELDS),
      byKey(
        System.Label.LOBA_AC_Capacidades_Ativos,
        LOBA_AC_Config.LINE_ASSET_FIELD
      ),
      bySwitch(
        System.Label.LOBA_AC_Capacidades_Ensaio,
        LOBA_AC_Config.REHEARSAL
      ),
      deleteActivity()
    };
    result.addAll(LOBA_AC_VerificarPlano.capabilityLines());
    return result;
  }

  /**
   * Deleting a task or a meeting needs its switch on and the user's Edit Tasks and Edit Events. Describe answers for
   * the running user with every permission set of his (the profile's own included), and unlike a query on the
   * assignments it works for a user who cannot read setup data.
   */
  private static String deleteActivity() {
    String name = System.Label.LOBA_AC_Capacidades_Apagar;
    if (!LOBA_AC_Config.isOn(LOBA_AC_Config.CAPABILITY_DELETE_ACTIVITY)) {
      return bySwitch(name, LOBA_AC_Config.CAPABILITY_DELETE_ACTIVITY);
    }
    Schema.DescribeSObjectResult tasks = Schema.SObjectType.Task;
    Schema.DescribeSObjectResult events = Schema.SObjectType.Event;
    if (tasks.isDeletable() && events.isDeletable()) {
      return bySwitch(name, LOBA_AC_Config.CAPABILITY_DELETE_ACTIVITY);
    }
    return byAccess(name, false, tasks.isDeletable() ? events : tasks);
  }

  /** Generating a PDF needs the page named and the right to create the document. */
  private static String pdf() {
    Schema.DescribeSObjectResult document = Schema.SObjectType.QuoteDocument;
    return document.isCreateable() ||
      String.isBlank(LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_PDF_PAGE))
      ? byKey(
          System.Label.LOBA_AC_Capacidades_PdfGerar,
          LOBA_AC_Config.QUOTE_PDF_PAGE
        )
      : byAccess(System.Label.LOBA_AC_Capacidades_PdfGerar, false, document);
  }

  /** On when the user has the object permission the action needs. */
  private static String byAccess(
    String name,
    Boolean allowed,
    Schema.DescribeSObjectResult lacking
  ) {
    return allowed
      ? String.format(
          System.Label.LOBA_AC_Capacidades_Sim,
          new List<String>{ name }
        )
      : String.format(
          System.Label.LOBA_AC_Capacidades_NaoAcesso,
          new List<String>{ name, lacking.getLabel() }
        );
  }

  /** On when the key has a value, which is shown. */
  private static String byKey(String name, String key) {
    String setting = LOBA_AC_Config.get(key);
    return String.isBlank(setting)
      ? String.format(
          System.Label.LOBA_AC_Capacidades_NaoChave,
          new List<String>{ name, key }
        )
      : String.format(
          System.Label.LOBA_AC_Capacidades_SimPor,
          new List<String>{ name, key, setting.trim() }
        );
  }

  /** On when the switch key is on. */
  private static String bySwitch(String name, String key) {
    return LOBA_AC_Config.isOn(key)
      ? String.format(
          System.Label.LOBA_AC_Capacidades_SimPor,
          new List<String>{ name, key, LOBA_AC_Config.get(key).trim() }
        )
      : String.format(
          System.Label.LOBA_AC_Capacidades_NaoInterruptor,
          new List<String>{ name, key }
        );
  }

  /** A rule of the settings and its value, or what a blank means. */
  private static String value(String name, String setting, String whenBlank) {
    return String.format(
      System.Label.LOBA_AC_Capacidades_Valor,
      new List<String>{
        name,
        String.isBlank(setting) ? whenBlank : setting.trim()
      }
    );
  }
}
