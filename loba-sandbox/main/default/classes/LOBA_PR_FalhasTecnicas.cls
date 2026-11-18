/**
 * Restricted technical diagnostics for derived writes and notifications. Only operation keys, record IDs and
 * Salesforce status codes are persisted: never exception messages, email addresses or customer/business text.
 * Called by trusted Apex, not exposed as an agent/Flow action. Logging must not roll back the originating save.
 * Clone of LOBA_FalhasTecnicas (Quotation Manager v28), 2026-11-18.
 */
public without sharing class LOBA_PR_FalhasTecnicas {
  public static final String PROPOSTAS_OPORTUNIDADE = 'PROPOSTAS_OPORTUNIDADE';
  public static final String PROPOSTAS_CONTA = 'PROPOSTAS_CONTA';
  public static final String REUNIOES = 'REUNIOES';
  public static final String ALERTA_EMAIL = 'ALERTA_EMAIL';
  public static final String ALERTA_NOTIFICACAO = 'ALERTA_NOTIFICACAO';
  public static final String ALERTA_ESTADO = 'ALERTA_ESTADO';
  /** The quote's PDF wasn't rendered or saved (LOBA_PR_GerarPdf); the step holds the exception type. */
  public static final String PDF_PROPOSTA = 'PDF_PROPOSTA';
  /** The daily risk run couldn't save a deal's score (LOBA_RiskScoringService), e.g. a validation rule blocked it. */
  public static final String RISCO = 'RISCO';
  /** The daily season run couldn't save an account's season fields (LOBA_AccountSeasonBatch). */
  public static final String EPOCA = 'EPOCA';
  /** The bell sent to the owner when an alert opens wasn't accepted (LOBA_RiskAlertService); not recoverable. */
  public static final String ALERTA_AVISO = 'ALERTA_AVISO';
  private static final Set<String> OPERATIONS = new Set<String>{
    PROPOSTAS_OPORTUNIDADE,
    PROPOSTAS_CONTA,
    REUNIOES,
    ALERTA_EMAIL,
    ALERTA_NOTIFICACAO,
    ALERTA_ESTADO,
    PDF_PROPOSTA,
    RISCO,
    EPOCA,
    ALERTA_AVISO
  };

  public class Falha {
    public String operacao;
    public Id registoId;
    public StatusCode codigo;
    public String passo;
    public Id destinatarioId;
    public String canal;
    public Datetime aceiteEm;

    public Falha(String operacao, Id registoId, StatusCode codigo) {
      this.operacao = operacao;
      this.registoId = registoId;
      this.codigo = codigo;
    }
  }

  /** Correlated codes for failed records; no entries for successful writes. */
  public static Boolean verificarResultados(
    String operacao,
    List<SObject> registos,
    List<Database.SaveResult> resultados
  ) {
    List<Falha> failures = new List<Falha>();
    for (Integer i = 0; i < resultados.size(); i++) {
      if (!resultados[i].isSuccess()) {
        for (Database.Error error : resultados[i].getErrors()) {
          failures.add(
            new Falha(operacao, registos[i].Id, error.getStatusCode())
          );
        }
      }
    }
    registar(failures);
    return failures.isEmpty();
  }

  /** A single partial insert for the batch, with a sanitized debug fallback if the diagnostic store fails. */
  public static void registar(List<Falha> failures) {
    List<LOBA_Falha_Tecnica__c> records = new List<LOBA_Falha_Tecnica__c>();
    for (Falha failure : failures) {
      if (failure == null || !OPERATIONS.contains(failure.operacao)) {
        continue;
      }
      records.add(
        new LOBA_Falha_Tecnica__c(
          LOBA_Operacao__c = failure.operacao,
          LOBA_Registo_Id__c = failure.registoId == null
            ? null
            : String.valueOf(failure.registoId),
          LOBA_Codigo__c = failure.codigo == null
            ? 'UNKNOWN_EXCEPTION'
            : String.valueOf(failure.codigo),
          LOBA_Estado__c = 'Aberta',
          LOBA_Passo__c = failure.passo,
          LOBA_Destinatario_Id__c = failure.destinatarioId == null
            ? null
            : String.valueOf(failure.destinatarioId),
          LOBA_Canal__c = failure.canal,
          LOBA_Aceite_Em__c = failure.aceiteEm
        )
      );
    }
    if (records.isEmpty()) {
      return;
    }
    try {
      List<Database.SaveResult> saved = Database.insert(
        records,
        false,
        AccessLevel.SYSTEM_MODE
      );
      for (Integer i = 0; i < saved.size(); i++) {
        if (!saved[i].isSuccess()) {
          System.debug(
            LoggingLevel.ERROR,
            'LOBA_DIAGNOSTIC_STORE_FAILURE ' +
              records[i].LOBA_Operacao__c +
              ' ' +
              records[i].LOBA_Registo_Id__c
          );
        }
      }
    } catch (DmlException ignored) {
      System.debug(LoggingLevel.ERROR, 'LOBA_DIAGNOSTIC_STORE_FAILURE');
    }
  }
}
