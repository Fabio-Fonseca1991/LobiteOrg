/**
 * Agent action "LOBA Reagendar" (Passo 6): moves what the rep missed, from the week status, to a new day. In two steps,
 * like LOBA Criar tarefa: without confirmar it checks the day and hour in his words (LOBA_AC_DataHora) and returns the
 * summary, with the warnings (holiday, weekend, a clash), and the request; with confirmar and that request it does it.
 * A meeting gets a new event on the new day (same subject, client, contact, place and duration; Resultado empty) and
 * the old one is marked Reagendada, so the history stays; a task gets the new due date. Re-reads the record first: what
 * the rep changed in between is not moved. User mode.
 *
 * @example
 * Item 1 of the status, «quinta», «10h» → «Vou passar a reunião … para quinta 23/10 às 10:00. Confirmas?»
 */
public with sharing class LOBA_AC_Reagendar {
  private static final String RESCHEDULED = 'Reagendada';
  private static final String HELD = 'Realizada';
  private static final Integer MAX_CLASHES = 2;
  private static final Integer DEFAULT_MINUTES = 60;
  private static final Set<String> MOVABLE = new Set<String>{
    LOBA_AC_EstadoSemanaRegras.FALHADA,
    LOBA_AC_EstadoSemanaRegras.POR_FAZER,
    LOBA_AC_EstadoSemanaRegras.NAO_REALIZADA,
    LOBA_AC_EstadoSemanaRegras.POR_CONFIRMAR
  };

  /**
   * What to move and to when, or the request to carry out.
   */
  public class Request {
    @InvocableVariable(
      label='Estado'
      description='Os itens numerados do último estado da semana'
    )
    public String estado;
    @InvocableVariable(
      label='Número'
      description='O número da tarefa ou reunião no estado da semana'
    )
    public Integer numero;
    @InvocableVariable(
      label='Dia'
      description='O novo dia nas palavras do comercial (amanhã, quinta, 30/11)'
    )
    public String dia;
    @InvocableVariable(
      label='Hora'
      description='A nova hora nas palavras do comercial (10h, 15:30, 10 e meia); obrigatória para reuniões'
    )
    public String hora;
    @InvocableVariable(
      label='Confirmar'
      description='Falso: só prepara e mostra o resumo. Verdadeiro: faz o pedido preparado, depois de o comercial confirmar'
    )
    public Boolean confirmar;
    @InvocableVariable(
      label='Pedido'
      description='O pedido preparado (só com confirmar)'
    )
    public String pedido;
  }

  /**
   * The summary to confirm, or what was done.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Resumo'
      description='O que vai ser feito (com avisos, para o comercial confirmar) ou o que foi feito'
    )
    public String resumo;
    @InvocableVariable(
      label='Pedido'
      description='O pedido preparado, guardado para a confirmação'
    )
    public String pedido;
  }

  /**
   * The prepared move: which record, what it is, and its new day and time.
   */
  @TestVisible
  private class Pedido {
    Id recordId;
    String tipo;
    String assunto;
    Date dia;
    /** "HH:mm", meetings only. */
    String hora;
  }

  /**
   * Prepares or carries out the moves.
   * @param requests One move each
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA AC Reagendar'
    description='Passa uma tarefa ou reunião falhada do estado da semana para outro dia: primeiro mostra o resumo, depois de o comercial confirmar faz a mudança.'
    category='LOBA'
  )
  public static List<Response> reagendar(List<Request> requests) {
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(
        request.confirmar == true ? carryOut(request) : prepare(request)
      );
    }
    return responses;
  }

  // ─── Prepare ─────────────────────────────────────────────────────────

  private static Response prepare(Request request) {
    Response response = failed(null);
    LOBA_AC_EstadoSemanaRegras.Item item = itemOf(request);
    if (item == null) {
      response.erro =
        'Não há o item ' +
        request.numero +
        ': diz o número de uma tarefa ou reunião do estado da semana.';
      return response;
    }
    if (!MOVABLE.contains(item.estado)) {
      response.erro =
        '«' +
        item.assunto +
        '» já está ' +
        (item.estado == LOBA_AC_EstadoSemanaRegras.REAGENDADA
          ? 'reagendada.'
          : 'feita.');
      return response;
    }
    Boolean meeting = item.tipo == LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO;
    Date today = LOBA_AC_DataHora.today();
    Date day;
    Time clock;
    try {
      day = LOBA_AC_DataHora.parseDay(
        request.dia,
        today,
        LOBA_AC_DataHora.Direction.FUTURE
      );
      clock = LOBA_AC_DataHora.parseTime(request.hora);
    } catch (TypeException e) {
      response.erro = 'Não percebi o dia ou a hora: diz por exemplo «quinta às 10h» ou «30/11».';
      return response;
    }
    if (day == null) {
      response.erro = 'Para quando? Diz o dia (por exemplo quinta ou 30/11).';
      return response;
    }
    if (meeting && clock == null) {
      response.erro = 'A que horas? Para reagendar a reunião preciso da hora.';
      return response;
    }
    // A task keeps only its new day: an hour the rep adds for it is not checked.
    String tooLate = passed(day, meeting ? clock : null);
    if (tooLate != null) {
      response.erro = tooLate;
      return response;
    }
    Pedido pedido = new Pedido();
    pedido.recordId = item.recordId;
    pedido.tipo = item.tipo;
    pedido.assunto = item.assunto;
    pedido.dia = day;
    pedido.hora = meeting ? timeText(clock) : null;
    List<String> warnings = warnings(pedido, clock);
    response.sucesso = true;
    response.erro = null;
    response.pedido = JSON.serialize(pedido);
    response.resumo =
      'Vou passar ' +
      (meeting ? 'a reunião' : 'a tarefa') +
      ' «' +
      item.assunto +
      '» para ' +
      when(pedido) +
      '.' +
      (warnings.isEmpty()
        ? ''
        : ' Atenção: ' + String.join(warnings, '; ') + '.') +
      ' Confirmas?';
    return response;
  }

  private static List<String> warnings(Pedido pedido, Time clock) {
    List<String> warnings = new List<String>();
    String dayText = dayMonth(pedido.dia);
    Map<Date, String> holidays = LOBA_AC_Feriados.holidays(
      pedido.dia,
      pedido.dia
    );
    if (holidays.containsKey(pedido.dia)) {
      warnings.add(dayText + ' é feriado (' + holidays.get(pedido.dia) + ')');
    } else if (LOBA_AC_PlanoSemana.weekdayIndex(pedido.dia) > 4) {
      warnings.add(dayText + ' é ' + LOBA_AC_DataHora.weekdayName(pedido.dia));
    }
    if (pedido.tipo != LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO) {
      return warnings;
    }
    Datetime starts = LOBA_AC_DataHora.inZone(pedido.dia, clock);
    Datetime ends = starts.addMinutes(DEFAULT_MINUTES);
    Integer clashes = 0;
    for (
      Event busy : LOBA_AC_CalendarSelector.selectOverlapping(
        UserInfo.getUserId(),
        starts,
        ends
      )
    ) {
      if (busy.Id == pedido.recordId || clashes == MAX_CLASHES) {
        continue;
      }
      warnings.add(
        'nessa hora já tens «' +
          busy.Subject +
          '» (' +
          (busy.IsAllDayEvent
            ? 'dia inteiro'
            : LOBA_AC_DataHora.localTime(busy.StartDateTime) +
              '–' +
              LOBA_AC_DataHora.localTime(busy.EndDateTime)) +
          ')'
      );
      clashes++;
    }
    return warnings;
  }

  // ─── Carry out ───────────────────────────────────────────────────────

  private static Response carryOut(Request request) {
    Pedido pedido;
    try {
      pedido = (Pedido) JSON.deserialize(request.pedido, Pedido.class);
    } catch (Exception e) {
      return failed(
        'O pedido não é válido: diz-me outra vez o que queres reagendar.'
      );
    }
    if (pedido?.recordId == null || pedido.dia == null) {
      return failed(
        'O pedido não é válido: diz-me outra vez o que queres reagendar.'
      );
    }
    Boolean meeting = pedido.tipo == LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO;
    Time clock;
    try {
      clock = meeting ? LOBA_AC_DataHora.parseTime(pedido.hora) : null;
    } catch (TypeException e) {
      clock = null;
    }
    if (meeting && clock == null) {
      return failed(
        'O pedido não é válido: diz-me outra vez o que queres reagendar.'
      );
    }
    // The rep may confirm long after the summary: a time that has passed by now is refused, as when preparing.
    String tooLate = passed(pedido.dia, clock);
    if (tooLate != null) {
      return failed('Não mudei nada. ' + tooLate);
    }
    return meeting ? moveMeeting(pedido, clock) : moveTask(pedido);
  }

  private static Response moveTask(Pedido pedido) {
    List<Task> records = [
      SELECT
        Id,
        Subject,
        IsClosed,
        ActivityDate,
        IsReminderSet,
        ReminderDateTime
      FROM Task
      WHERE Id = :pedido.recordId
      WITH USER_MODE
      LIMIT 1
    ];
    if (records.isEmpty()) {
      return failed('Já não encontro a tarefa «' + pedido.assunto + '».');
    }
    Task record = records[0];
    if (record.IsClosed) {
      return failed(
        'A tarefa «' + record.Subject + '» já está feita: não a mudei.'
      );
    }
    // Only the fields that change: a queried task carries read-only ones (IsClosed) that user mode refuses.
    Task change = new Task(Id = record.Id, ActivityDate = pedido.dia);
    if (record.IsReminderSet == true && record.ReminderDateTime != null) {
      change.ReminderDateTime = LOBA_AC_DataHora.inZone(
        pedido.dia,
        Time.newInstance(9, 0, 0, 0)
      );
    }
    Database.SaveResult saved = Database.update(
      change,
      false,
      AccessLevel.USER_MODE
    );
    if (!saved.isSuccess()) {
      return failed(
        'Não foi possível mudar a tarefa: ' + saved.getErrors()[0].getMessage()
      );
    }
    return done(
      'Passei a tarefa «' + record.Subject + '» para ' + when(pedido) + '.'
    );
  }

  private static Response moveMeeting(Pedido pedido, Time clock) {
    List<Event> records = [
      SELECT
        Id,
        Subject,
        StartDateTime,
        EndDateTime,
        DurationInMinutes,
        WhatId,
        WhoId,
        Location,
        Description,
        LOBA_Resultado__c,
        LOBA_Plano_Semana__c
      FROM Event
      WHERE Id = :pedido.recordId
      WITH USER_MODE
      LIMIT 1
    ];
    if (records.isEmpty()) {
      return failed('Já não encontro a reunião «' + pedido.assunto + '».');
    }
    Event old = records[0];
    if (old.LOBA_Resultado__c == HELD || old.LOBA_Resultado__c == RESCHEDULED) {
      return failed(
        'A reunião «' +
          old.Subject +
          '» já está marcada como ' +
          (old.LOBA_Resultado__c == HELD ? 'realizada' : 'reagendada') +
          ': não a mudei.'
      );
    }
    Integer minutes = old.DurationInMinutes ??
      (old.EndDateTime == null ||
        old.StartDateTime == null
        ? DEFAULT_MINUTES
        : (Integer) ((old.EndDateTime.getTime() - old.StartDateTime.getTime()) /
          60000));
    Datetime starts = LOBA_AC_DataHora.inZone(pedido.dia, clock);
    Event fresh = new Event(
      Subject = old.Subject,
      StartDateTime = starts,
      EndDateTime = starts.addMinutes(minutes),
      WhatId = old.WhatId,
      WhoId = old.WhoId,
      Location = old.Location,
      Description = String.isBlank(old.Description)
        ? 'Reagendada de ' +
          dayMonth(LOBA_AC_DataHora.localDay(old.StartDateTime)) +
          ' ' +
          LOBA_AC_DataHora.localTime(old.StartDateTime) +
          '.'
        : old.Description +
          '\n\nReagendada de ' +
          dayMonth(LOBA_AC_DataHora.localDay(old.StartDateTime)) +
          ' ' +
          LOBA_AC_DataHora.localTime(old.StartDateTime) +
          '.'
    );
    // No plan week on the new meeting: it is the rep's own decision, so cancelling a plan keeps it and it is never
    // taken for a plan of another week.
    Savepoint before = Database.setSavepoint();
    try {
      Database.insert(fresh, true, AccessLevel.USER_MODE);
      Database.update(
        new Event(Id = old.Id, LOBA_Resultado__c = RESCHEDULED),
        true,
        AccessLevel.USER_MODE
      );
    } catch (DmlException e) {
      Database.rollback(before);
      return failed(
        'Não foi possível reagendar a reunião: ' + e.getDmlMessage(0)
      );
    }
    return done(
      'Reagendei a reunião «' +
        old.Subject +
        '» para ' +
        when(pedido) +
        ' (a anterior ficou como reagendada).'
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  /**
   * Why the new day or time can't be used, or null when it is still ahead.
   * @param day The new day
   * @param clock The new time (meetings), or null (tasks)
   * @return «Esse dia já passou…» or «Essa hora já passou…», or null
   */
  private static String passed(Date day, Time clock) {
    if (day < LOBA_AC_DataHora.today()) {
      return 'Esse dia já passou: escolhe hoje ou um dia à frente.';
    }
    if (clock != null && LOBA_AC_DataHora.inZone(day, clock) < Datetime.now()) {
      return 'Essa hora já passou: escolhe outra.';
    }
    return null;
  }

  private static LOBA_AC_EstadoSemanaRegras.Item itemOf(Request request) {
    if (String.isBlank(request.estado) || request.numero == null) {
      return null;
    }
    List<LOBA_AC_EstadoSemanaRegras.Item> items;
    try {
      items = (List<LOBA_AC_EstadoSemanaRegras.Item>) JSON.deserialize(
        request.estado,
        List<LOBA_AC_EstadoSemanaRegras.Item>.class
      );
    } catch (JSONException e) {
      return null;
    }
    for (LOBA_AC_EstadoSemanaRegras.Item item : items) {
      if (item.numero == request.numero) {
        return item;
      }
    }
    return null;
  }

  /** "quinta 23/10 às 10:00", or "quinta 23/10" for a task. */
  private static String when(Pedido pedido) {
    return LOBA_AC_DataHora.weekdayName(pedido.dia) +
      ' ' +
      dayMonth(pedido.dia) +
      (pedido.hora == null ? '' : ' às ' + pedido.hora);
  }

  private static String timeText(Time clock) {
    return String.valueOf(clock.hour()).leftPad(2, '0') +
      ':' +
      String.valueOf(clock.minute()).leftPad(2, '0');
  }

  private static String dayMonth(Date day) {
    return String.valueOf(day.day()).leftPad(2, '0') +
      '/' +
      String.valueOf(day.month()).leftPad(2, '0');
  }

  private static Response failed(String message) {
    Response response = new Response();
    response.sucesso = false;
    response.erro = message;
    return response;
  }

  private static Response done(String summary) {
    Response response = new Response();
    response.sucesso = true;
    response.resumo = summary;
    return response;
  }
}
