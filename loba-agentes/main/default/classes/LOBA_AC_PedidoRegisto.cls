/**
 * One task, meeting or log of an interaction, resolved and ready to create (Passo 6, task 5): what "LOBA Criar
 * tarefa" shows the rep before his OK, carried as JSON in the agent's variable until he confirms, then turned into a
 * Task or an Event. Holds the record's words too, so the summary he confirms is exactly what gets created.
 *
 * @example
 * LOBA_AC_PedidoRegisto pedido = LOBA_AC_PedidoRegisto.fromJson(json);
 * insert pedido.toRecord();
 */
public with sharing class LOBA_AC_PedidoRegisto {
  public static final String KIND_TASK = 'tarefa';
  public static final String KIND_MEETING = 'reuniao';
  public static final String KIND_LOG = 'registo';
  /** Channels (values of Contact.LOBA_Canal_Preferido__c). */
  public static final String CHANNEL_IN_PERSON = 'Presencial';
  public static final String CHANNEL_PHONE = 'Telefone';
  public static final String CHANNEL_WHATSAPP = 'WhatsApp';
  public static final String CHANNEL_EMAIL = 'Email';
  /** Length of a meeting. */
  public static final Integer MEETING_MINUTES = 60;
  private static final String COMPLETED = 'Completed';
  private static final String CALL_SUBTYPE = 'Call';
  private static final String TASK_SUBTYPE = 'Task';

  /** KIND_TASK, KIND_MEETING or KIND_LOG. */
  public String tipo;
  /** How: Telefone, WhatsApp, Email, Presencial or null (LOBA_Canal_Preferido__c values). */
  public String canal;
  /** Subject of the record. */
  public String assunto;
  /** The opportunity or account it is linked to. */
  public Id relacionadoId;
  /** "oportunidade <name>" or "conta <name>". */
  public String relacionado;
  /** The account (for the subject and the address). */
  public String conta;
  /** The contact; null when none. */
  public Id contactoId;
  public String contacto;
  /** Day (due date, meeting day or day it happened). */
  public Date dia;
  /** "HH:mm" in Lisbon: the meeting start, or the task reminder; null for none. */
  public String hora;
  /** Meeting place (the account's address). */
  public String local;
  /** The rep's note (description). */
  public String nota;
  /** Holidays, weekends and calendar clashes to tell the rep before he confirms. */
  public List<String> avisos = new List<String>();

  /**
   * Parses a request prepared before.
   * @param json The request as JSON
   * @return The request
   * @throws JSONException When the text is not a request
   */
  public static LOBA_AC_PedidoRegisto fromJson(String json) {
    LOBA_AC_PedidoRegisto pedido = (LOBA_AC_PedidoRegisto) System.JSON.deserialize(
      json,
      LOBA_AC_PedidoRegisto.class
    );
    pedido.avisos = pedido.avisos ?? new List<String>();
    return pedido;
  }

  /**
   * @return The request as compact JSON
   */
  public String toJson() {
    return System.JSON.serialize(this, true);
  }

  /**
   * Start of the meeting, or the task reminder, in Lisbon.
   * @return The instant; null without an hour
   */
  public Datetime starts() {
    return hora == null
      ? null
      : LOBA_AC_DataHora.lisbon(dia, LOBA_AC_DataHora.parseTime(hora));
  }

  /**
   * The record to insert: an Event for a meeting, a Task otherwise (completed for a log).
   * @return Unsaved Task or Event
   */
  public SObject toRecord() {
    if (tipo == KIND_MEETING) {
      return new Event(
        Subject = assunto.left(255),
        ActivityDateTime = starts(),
        DurationInMinutes = MEETING_MINUTES,
        WhatId = relacionadoId,
        WhoId = contactoId,
        Location = local,
        Description = nota,
        ShowAs = 'Busy'
      );
    }
    Task record = new Task(
      Subject = assunto.left(255),
      ActivityDate = dia,
      WhatId = relacionadoId,
      WhoId = contactoId,
      Description = nota,
      TaskSubtype = canal == LOBA_AC_PedidoRegisto.CHANNEL_PHONE
        ? CALL_SUBTYPE
        : TASK_SUBTYPE
    );
    if (tipo == KIND_LOG) {
      record.Status = COMPLETED;
    } else if (hora != null && starts() > Datetime.now()) {
      record.IsReminderSet = true;
      record.ReminderDateTime = starts();
    }
    return record;
  }

  /**
   * What will be created, for the rep to confirm.
   * @param today Today
   * @return E.g. "Vou marcar «Reunião com Nuno Valente · Cervejaria Ramiro» quinta 22/10/2026, das 15:00 às 16:00, …"
   */
  public String preview(Date today) {
    String text;
    if (tipo == KIND_MEETING) {
      text =
        'Vou marcar «' +
        assunto +
        '» ' +
        dayText(today) +
        ', das ' +
        hora +
        ' às ' +
        LOBA_AC_DataHora.lisbonTime(starts().addMinutes(MEETING_MINUTES)) +
        (String.isBlank(local) ? '' : ', em ' + local);
    } else if (tipo == KIND_LOG) {
      text = 'Vou registar «' + assunto + '» como feita ' + dayText(today);
    } else {
      text =
        'Vou criar a tarefa «' +
        assunto +
        '» para ' +
        dayText(today) +
        (hora == null ? '' : ', com lembrete às ' + hora);
    }
    text += ', ligada à ' + relacionado + noteText() + '.';
    for (String aviso : avisos) {
      text += ' Atenção: ' + aviso + '.';
    }
    return text + ' Confirmas?';
  }

  /**
   * What was created.
   * @param today Today
   * @return E.g. "Marquei «…» quinta 22/10/2026 às 15:00: está no teu Calendário."
   */
  public String done(Date today) {
    if (tipo == KIND_MEETING) {
      return 'Marquei «' +
        assunto +
        '» ' +
        dayText(today) +
        ' às ' +
        hora +
        ': está no teu Calendário.';
    }
    if (tipo == KIND_LOG) {
      return 'Registei «' +
        assunto +
        '» como feita ' +
        dayText(today) +
        ': fica no histórico da ' +
        relacionado +
        ' e conta como atividade.';
    }
    return 'Criei a tarefa «' +
      assunto +
      '» para ' +
      dayText(today) +
      ': está nas tuas Tarefas.';
  }

  /** "hoje (16/10/2026)", "amanhã (17/10/2026)", "ontem (…)" or "quinta 22/10/2026". */
  private String dayText(Date today) {
    String day = LOBA_AC_OpportunityContextFormatter.formatDate(dia);
    Integer offset = today.daysBetween(dia);
    if (offset == 0) {
      return 'hoje (' + day + ')';
    }
    if (offset == 1) {
      return 'amanhã (' + day + ')';
    }
    if (offset == -1) {
      return 'ontem (' + day + ')';
    }
    return LOBA_AC_DataHora.weekdayName(dia) + ' ' + day;
  }

  private String noteText() {
    return String.isBlank(nota) ? '' : ', com a nota «' + nota + '»';
  }
}
