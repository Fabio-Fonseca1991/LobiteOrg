/**
 * One source of the week plan, parsed from a row of LOBA_Fonte_Plano__mdt: which of the rep's records enter the plan, on
 * which day, as which kind of item and with which text. Rows are ordered by LOBA_Ordem__c then DeveloperName; at most
 * MAX_ACTIVE active rows are read. A test cannot create custom metadata, so it dictates the rows through
 * recordsOverride.
 *
 * @example
 * for (LOBA_AC_FontePlano source : LOBA_AC_FontePlano.ativas()) {
 *   System.debug(source.id + ' ' + source.objeto);
 * }
 */
public with sharing class LOBA_AC_FontePlano implements Comparable {
  public static final String VISITA = 'Visita';
  public static final String CHAMADA = 'Chamada';
  public static final String MENSAGEM = 'Mensagem';
  public static final String TAREFA = 'Tarefa';
  public static final String LEMBRETE = 'Lembrete';
  public static final String AUTO = 'Auto';
  /** At most this many active rows are read; the rest are ignored and the self-check says so. */
  public static final Integer MAX_ACTIVE = 20;
  /** The order of a row without one: after every row that has it. */
  private static final Integer LAST = 999999;

  /** DeveloperName: the Item's fonte. */
  public String id;
  /** MasterLabel: the fallback subject. */
  public String nome;
  public Boolean ativa = false;
  /** Null counts as 999999. */
  public Integer ordem;
  public String objeto = '';
  public String filtro = '';
  public String campoData = '';
  /** Null counts as 0. */
  public Integer desvioDias;
  public Integer diaAlvo;
  /** One of the constants above; '' when the row has none. */
  public String acao = '';
  public String ligacao = '';
  public String local = '';
  public String assunto = '';
  public String motivo = '';
  public Boolean semProximoPasso = false;
  public Boolean prioridadeAlta = false;
  public String classe = '';

  /** Test only: the rows a test dictates (a test cannot create custom metadata). Null reads the org. */
  @TestVisible
  private static List<LOBA_AC_FontePlano> recordsOverride;

  /**
   * The row of a metadata record: text trimmed and never null, checkboxes never null, numbers null when blank.
   * @param registo A LOBA_Fonte_Plano__mdt record
   * @return The row
   */
  public static LOBA_AC_FontePlano de(LOBA_Fonte_Plano__mdt registo) {
    LOBA_AC_FontePlano source = new LOBA_AC_FontePlano();
    source.id = registo.DeveloperName;
    source.nome = registo.MasterLabel;
    source.ativa = registo.LOBA_Ativa__c == true;
    source.ordem = whole(registo.LOBA_Ordem__c);
    source.objeto = text(registo.LOBA_Objeto__c);
    source.filtro = text(registo.LOBA_Filtro__c);
    source.campoData = text(registo.LOBA_Campo_Data__c);
    source.desvioDias = whole(registo.LOBA_Desvio_Dias__c);
    source.diaAlvo = whole(registo.LOBA_Dia_Alvo__c);
    source.acao = text(registo.LOBA_Acao__c);
    source.ligacao = text(registo.LOBA_Ligacao__c);
    source.local = text(registo.LOBA_Local__c);
    source.assunto = text(registo.LOBA_Assunto__c);
    source.motivo = text(registo.LOBA_Motivo__c);
    source.semProximoPasso = registo.LOBA_Sem_Proximo_Passo__c == true;
    source.prioridadeAlta = registo.LOBA_Prioridade_Alta__c == true;
    source.classe = text(registo.LOBA_Classe__c);
    return source;
  }

  /**
   * Every row, active or not, ordered by ordem then id (the override when a test set one).
   * @return A new list
   */
  public static List<LOBA_AC_FontePlano> todas() {
    List<LOBA_AC_FontePlano> rows = new List<LOBA_AC_FontePlano>();
    if (recordsOverride != null) {
      rows.addAll(recordsOverride);
    } else {
      for (LOBA_Fonte_Plano__mdt record : lerDaOrg()) {
        rows.add(de(record));
      }
    }
    rows.sort();
    return rows;
  }

  /** The org's rows, read once per transaction. */
  private static List<LOBA_Fonte_Plano__mdt> orgRows;

  /**
   * Whether the org's rows are read. Off under test: a test cannot insert custom metadata, so a package test that read
   * a client org's rows would give a different result in each org; it sees none, or its recordsOverride. A test that
   * proves the query turns it on.
   */
  @TestVisible
  private static Boolean useOrgRecords = !Test.isRunningTest();

  /**
   * SOQL, not getAll(): getAll() cuts long text fields (the filter) to 255 characters. System mode: the rows are the
   * organisation's settings, read like the other LOBA settings; the plan itself reads as the user.
   */
  private static List<LOBA_Fonte_Plano__mdt> lerDaOrg() {
    if (orgRows == null && !useOrgRecords) {
      orgRows = new List<LOBA_Fonte_Plano__mdt>();
    }
    if (orgRows == null) {
      orgRows = [
        SELECT
          DeveloperName,
          MasterLabel,
          LOBA_Ativa__c,
          LOBA_Ordem__c,
          LOBA_Objeto__c,
          LOBA_Filtro__c,
          LOBA_Campo_Data__c,
          LOBA_Desvio_Dias__c,
          LOBA_Dia_Alvo__c,
          LOBA_Acao__c,
          LOBA_Ligacao__c,
          LOBA_Local__c,
          LOBA_Assunto__c,
          LOBA_Motivo__c,
          LOBA_Sem_Proximo_Passo__c,
          LOBA_Prioridade_Alta__c,
          LOBA_Classe__c
        FROM LOBA_Fonte_Plano__mdt
        WITH SYSTEM_MODE
      ];
    }
    return orgRows;
  }

  /**
   * The active rows, ordered by ordem then id, at most MAX_ACTIVE (the lowest orders stay).
   * @return A new list
   */
  public static List<LOBA_AC_FontePlano> ativas() {
    List<LOBA_AC_FontePlano> active = new List<LOBA_AC_FontePlano>();
    for (LOBA_AC_FontePlano source : todas()) {
      if (source.ativa == true && active.size() < MAX_ACTIVE) {
        active.add(source);
      }
    }
    return active;
  }

  /** Orders by ordem (blank last) then id. */
  public Integer compareTo(Object other) {
    LOBA_AC_FontePlano that = (LOBA_AC_FontePlano) other;
    Integer mine = ordem != null ? ordem : LAST;
    Integer theirs = that.ordem != null ? that.ordem : LAST;
    if (mine != theirs) {
      return mine < theirs ? -1 : 1;
    }
    return (id == null ? '' : id).compareTo(that.id == null ? '' : that.id);
  }

  private static Integer whole(Decimal value) {
    return value == null ? null : value.intValue();
  }

  private static String text(String value) {
    return value == null ? '' : value.trim();
  }
}
