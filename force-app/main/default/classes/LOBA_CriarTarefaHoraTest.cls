/**
 * Tests for the hour of "LOBA Criar tarefa": no task or meeting at an hour that has passed, and «o mais cedo possível»
 * as the next full working hour (Fábio, 2026-10-29: at 14:00 a task was made for 09:00). The clock is fixed: the work
 * class takes today and now.
 */
@IsTest
private class LOBA_CriarTarefaHoraTest {
  /** A Wednesday. */
  private static final Date WEDNESDAY = Date.newInstance(2026, 11, 4);
  private static final Date FRIDAY = Date.newInstance(2026, 11, 6);

  @IsTest
  static void shouldRefuseATaskToday_AtAnHourThatHasPassed() {
    LOBA_CriarTarefaTrabalho work = new LOBA_CriarTarefaTrabalho(
      words('tarefa', 'hoje', '9h'),
      WEDNESDAY,
      at(WEDNESDAY, 14, 0)
    );

    Assert.isNotNull(work.error, 'Refused');
    Assert.isTrue(work.error.startsWith('Essa hora já passou'), work.error);
  }

  @IsTest
  static void shouldKeepATaskToday_AtAnHourStillToCome() {
    LOBA_CriarTarefaTrabalho work = new LOBA_CriarTarefaTrabalho(
      words('tarefa', 'hoje', '16h'),
      WEDNESDAY,
      at(WEDNESDAY, 14, 0)
    );

    Assert.isNull(work.error, 'Accepted: ' + work.error);
    Assert.areEqual(WEDNESDAY, work.day, 'Today');
  }

  @IsTest
  static void shouldRefuseToCreateAPreparedTask_WhoseHourHasPassed() {
    LOBA_PedidoRegisto prepared = new LOBA_PedidoRegisto();
    prepared.tipo = LOBA_PedidoRegisto.KIND_TASK;
    prepared.assunto = 'Ligar ao cliente';
    prepared.relacionado = 'Teste';
    prepared.dia = WEDNESDAY;
    prepared.hora = '09:00';
    LOBA_CriarTarefa.Request request = new LOBA_CriarTarefa.Request();
    request.confirmar = true;
    request.pedido = JSON.serialize(prepared);

    LOBA_CriarTarefaTrabalho work = new LOBA_CriarTarefaTrabalho(
      request,
      WEDNESDAY,
      at(WEDNESDAY, 14, 0)
    );

    Assert.isNotNull(work.error, 'Refused');
    Assert.isTrue(work.error.contains('já passou'), work.error);
  }

  @IsTest
  static void shouldTakeTheNextFullHour_WhenAskedAsSoonAsPossible() {
    LOBA_CriarTarefaTrabalho work = new LOBA_CriarTarefaTrabalho(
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
    LOBA_CriarTarefaTrabalho afterWork = new LOBA_CriarTarefaTrabalho(
      words('tarefa', 'o quanto antes', null),
      WEDNESDAY,
      at(WEDNESDAY, 19, 30)
    );
    LOBA_CriarTarefaTrabalho fridayEvening = new LOBA_CriarTarefaTrabalho(
      words('reunião', null, 'o mais cedo possível'),
      FRIDAY,
      at(FRIDAY, 20, 0)
    );

    Assert.areEqual(WEDNESDAY.addDays(1), afterWork.day, 'Thursday');
    Assert.areEqual(Time.newInstance(9, 0, 0, 0), afterWork.clock, '09:00');
    Assert.areEqual(FRIDAY.addDays(3), fridayEvening.day, 'Monday');
    Assert.isNull(fridayEvening.error, 'A meeting too: ' + fridayEvening.error);
  }

  private static LOBA_CriarTarefa.Request words(
    String kind,
    String day,
    String hour
  ) {
    LOBA_CriarTarefa.Request request = new LOBA_CriarTarefa.Request();
    request.tipo = kind;
    request.canal = 'telefone';
    request.data = day;
    request.hora = hour;
    request.relacionado = 'Teste';
    return request;
  }

  private static Datetime at(Date day, Integer hour, Integer minute) {
    return LOBA_DataHora.lisbon(day, Time.newInstance(hour, minute, 0, 0));
  }
}
