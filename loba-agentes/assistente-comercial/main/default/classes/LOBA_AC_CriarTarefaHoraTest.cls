/**
 * Tests for the hour of "LOBA Criar tarefa": no task or meeting at an hour that has passed, and «o mais cedo possível»
 * as the next full working hour (Fábio, 2026-10-29: at 14:00 a task was made for 09:00). The clock is fixed: the work
 * class takes today and now. So are the holidays where «o mais cedo possível» looks for a working day, because the
 * org's Business Hours could have one on these dates (LOBA_AC_Feriados.fixedHolidays).
 */
@IsTest
private class LOBA_AC_CriarTarefaHoraTest {
  /** A Wednesday. */
  private static final Date WEDNESDAY = Date.newInstance(2026, 11, 4);
  private static final Date FRIDAY = Date.newInstance(2026, 11, 6);

  @IsTest
  static void shouldRefuseATaskToday_AtAnHourThatHasPassed() {
    LOBA_AC_CriarTarefaTrabalho work = new LOBA_AC_CriarTarefaTrabalho(
      words('tarefa', 'hoje', '9h'),
      WEDNESDAY,
      at(WEDNESDAY, 14, 0)
    );

    Assert.isNotNull(work.error, 'Refused');
    Assert.isTrue(work.error.startsWith('Essa hora já passou'), work.error);
  }

  @IsTest
  static void shouldKeepATaskToday_AtAnHourStillToCome() {
    LOBA_AC_CriarTarefaTrabalho work = new LOBA_AC_CriarTarefaTrabalho(
      words('tarefa', 'hoje', '16h'),
      WEDNESDAY,
      at(WEDNESDAY, 14, 0)
    );

    Assert.isNull(work.error, 'Accepted: ' + work.error);
    Assert.areEqual(WEDNESDAY, work.day, 'Today');
  }

  @IsTest
  static void shouldRefuseToCreateAPreparedTask_WhoseHourHasPassed() {
    LOBA_AC_PedidoRegisto prepared = new LOBA_AC_PedidoRegisto();
    prepared.tipo = LOBA_AC_PedidoRegisto.KIND_TASK;
    prepared.assunto = 'Ligar ao cliente';
    prepared.relacionado = 'Teste';
    prepared.dia = WEDNESDAY;
    prepared.hora = '09:00';
    LOBA_AC_CriarTarefa.Request request = new LOBA_AC_CriarTarefa.Request();
    request.confirmar = true;
    request.pedido = JSON.serialize(prepared);

    LOBA_AC_CriarTarefaTrabalho work = new LOBA_AC_CriarTarefaTrabalho(
      request,
      WEDNESDAY,
      at(WEDNESDAY, 14, 0)
    );

    Assert.isNotNull(work.error, 'Refused');
    Assert.isTrue(work.error.contains('já passou'), work.error);
  }

  @IsTest
  static void shouldTakeTheNextFullHour_WhenAskedAsSoonAsPossible() {
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>();

    LOBA_AC_CriarTarefaTrabalho work = new LOBA_AC_CriarTarefaTrabalho(
      words('tarefa', null, 'o mais cedo possível'),
      WEDNESDAY,
      at(WEDNESDAY, 14, 20)
    );

    Assert.isNull(work.error, 'Accepted: ' + work.error);
    Assert.areEqual(WEDNESDAY, work.day, 'Today');
    Assert.areEqual(Time.newInstance(15, 0, 0, 0), work.clock, '15:00');
  }

  @IsTest
  static void shouldTakeTheNextWorkdayMorning_WhenAsSoonAsPossibleComesAfterHours() {
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>();

    LOBA_AC_CriarTarefaTrabalho afterWork = new LOBA_AC_CriarTarefaTrabalho(
      words('tarefa', 'o quanto antes', null),
      WEDNESDAY,
      at(WEDNESDAY, 19, 30)
    );
    LOBA_AC_CriarTarefaTrabalho fridayEvening = new LOBA_AC_CriarTarefaTrabalho(
      words('reunião', null, 'o mais cedo possível'),
      FRIDAY,
      at(FRIDAY, 20, 0)
    );

    Assert.areEqual(WEDNESDAY.addDays(1), afterWork.day, 'Thursday');
    Assert.areEqual(Time.newInstance(9, 0, 0, 0), afterWork.clock, '09:00');
    Assert.areEqual(FRIDAY.addDays(3), fridayEvening.day, 'Monday');
    Assert.isNull(fridayEvening.error, 'A meeting too: ' + fridayEvening.error);
  }

  @IsTest
  static void shouldTakeTheMorningAfterAHoliday_WhenAsSoonAsPossibleFallsOnOne() {
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>{
      WEDNESDAY.addDays(1) => 'Feriado de teste'
    };

    LOBA_AC_CriarTarefaTrabalho afterWork = new LOBA_AC_CriarTarefaTrabalho(
      words('tarefa', null, 'o mais cedo possível'),
      WEDNESDAY,
      at(WEDNESDAY, 19, 30)
    );

    Assert.isNull(afterWork.error, 'Accepted: ' + afterWork.error);
    Assert.areEqual(FRIDAY, afterWork.day, 'Friday: Thursday is a holiday');
    Assert.areEqual(Time.newInstance(9, 0, 0, 0), afterWork.clock, '09:00');
  }

  @IsTest
  static void shouldPrepareACall_WhenTheRepSaysLigaAsSoonAsPossible() {
    // Agent test run 2026-10-29: «Liga ao Rui Matos do Grande Real o mais cedo possível» came back asking whether it
    // was a task, a meeting or a log; the model passed his verb as the type.
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>();

    for (String said : new List<String>{ 'liga', 'ligação', 'telefonar' }) {
      LOBA_AC_CriarTarefaTrabalho work = new LOBA_AC_CriarTarefaTrabalho(
        words(said, null, 'o mais cedo possível'),
        WEDNESDAY,
        at(WEDNESDAY, 14, 20)
      );

      Assert.isNull(work.error, said + ': ' + work.error);
      Assert.areEqual(LOBA_AC_PedidoRegisto.KIND_TASK, work.kind, said);
      Assert.areEqual(Time.newInstance(15, 0, 0, 0), work.clock, said);
    }
  }

  @IsTest
  static void shouldTakeTheKindFromTheChannel_WhenTheTypeSaysNone() {
    LOBA_AC_CriarTarefa.Request call = words('', 'amanhã', '10h');
    LOBA_AC_CriarTarefa.Request visit = words(null, 'amanhã', '10h');
    visit.canal = 'presencial';

    LOBA_AC_CriarTarefaTrabalho byPhone = new LOBA_AC_CriarTarefaTrabalho(
      call,
      WEDNESDAY,
      at(WEDNESDAY, 14, 0)
    );
    LOBA_AC_CriarTarefaTrabalho inPerson = new LOBA_AC_CriarTarefaTrabalho(
      visit,
      WEDNESDAY,
      at(WEDNESDAY, 14, 0)
    );

    Assert.areEqual(
      LOBA_AC_PedidoRegisto.KIND_TASK,
      byPhone.kind,
      'A phone call is a task: ' + byPhone.error
    );
    Assert.areEqual(
      LOBA_AC_PedidoRegisto.KIND_MEETING,
      inPerson.kind,
      'In person is a meeting: ' + inPerson.error
    );
  }

  private static LOBA_AC_CriarTarefa.Request words(
    String kind,
    String day,
    String hour
  ) {
    LOBA_AC_CriarTarefa.Request request = new LOBA_AC_CriarTarefa.Request();
    request.tipo = kind;
    request.canal = 'telefone';
    request.data = day;
    request.hora = hour;
    request.relacionado = 'Teste';
    return request;
  }

  private static Datetime at(Date day, Integer hour, Integer minute) {
    return LOBA_AC_DataHora.inZone(day, Time.newInstance(hour, minute, 0, 0));
  }
}
