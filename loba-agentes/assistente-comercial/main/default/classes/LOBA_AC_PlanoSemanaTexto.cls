/**
 * The week plan as the rep reads it in the chat (pt-PT): a header with the counts, the holidays, then each day with its
 * numbered items (visits by hour first, then calls, messages and tasks, each with its reason), what was left out, and
 * the reminders already in the calendar under «Já marcado», never numbered. The numbers are the ones the rep uses to
 * adjust the plan («tira a 3»). Every sentence is a Custom Label.
 *
 * An item is a line «- (3) 10:00 Visita · Cliente — motivo»: a bullet with the number in brackets, not «3. », because
 * the answer is Markdown, where a numbered list that does not start at 1 runs into the day line and a rendered list
 * loses its numbers.
 *
 * @example
 * String text = LOBA_AC_PlanoSemanaTexto.summary(plan);
 * String label = LOBA_AC_PlanoSemanaTexto.weekLabel(plan); // «semana 50 · 07 a 11/12/2026»
 */
public with sharing class LOBA_AC_PlanoSemanaTexto {
  /** Plans for a week starting within this many days read today's facts without a note. */
  private static final Integer FRESH_DAYS = 7;
  /** Names listed in «já marcado» and «não couberam» before «e mais N». */
  private static final Integer MAX_NAMES = 6;
  /** Reminders listed before «e mais N». */
  private static final Integer MAX_REMINDERS = 10;

  private LOBA_AC_PlanoSemanaTexto() {
    // Static methods only.
  }

  /**
   * The plan as text.
   * @param plan The plan
   * @return Header, holidays, days with their items, what was left out and the reminders
   */
  public static String summary(LOBA_AC_PlanoSemana plan) {
    List<String> lines = new List<String>{ header(plan) };
    if (!plan.feriados.isEmpty()) {
      lines.add(
        String.format(
          System.Label.LOBA_AC_Plano_Feriados,
          new List<String>{ holidays(plan) }
        )
      );
    }
    Date current = null;
    for (LOBA_AC_PlanoSemana.Item item : plan.itens) {
      if (item.dia != current) {
        current = item.dia;
        lines.add('');
        lines.add(dayHeader(current));
      }
      lines.add(line(item));
    }
    if (!plan.jaMarcadas.isEmpty()) {
      lines.add('');
      lines.add(
        String.format(
          System.Label.LOBA_AC_Plano_JaMarcadas,
          new List<String>{ names(plan.jaMarcadas) }
        )
      );
    }
    if (!plan.naoCabem.isEmpty()) {
      lines.add('');
      lines.add(
        String.format(
          System.Label.LOBA_AC_Plano_NaoCouberam,
          new List<String>{
            String.valueOf(LOBA_AC_PlanoConfig.tasksPerDay()),
            names(plan.naoCabem)
          }
        )
      );
    }
    if (!plan.lembretes.isEmpty()) {
      lines.add('');
      lines.add(System.Label.LOBA_AC_Plano_JaMarcado);
      lines.addAll(reminders(plan.lembretes));
    }
    return String.join(lines, '\n');
  }

  /**
   * The plan's week as the rep reads it.
   * @param plan The plan
   * @return E.g. «semana 50 · 07 a 11/12/2026»
   */
  public static String weekLabel(LOBA_AC_PlanoSemana plan) {
    return String.format(
      System.Label.LOBA_AC_Plano_Semana,
      new List<String>{ weekNumber(plan.semana), period(plan.inicio, plan.fim) }
    );
  }

  /**
   * A period as the rep reads it: «07 a 11/12/2026», «28/09 a 02/10/2026» or «28/12/2026 a 01/01/2027».
   * @param fromDay First day
   * @param toDay Last day
   * @return The period
   */
  public static String period(Date fromDay, Date toDay) {
    if (fromDay == toDay) {
      return fullDate(toDay);
    }
    String first = fromDay.year() != toDay.year()
      ? fullDate(fromDay)
      : fromDay.month() != toDay.month()
          ? dayMonth(fromDay)
          : two(fromDay.day());
    return String.format(
      System.Label.LOBA_AC_Plano_Periodo,
      new List<String>{ first, fullDate(toDay) }
    );
  }

  /** «2026-W43» gives «43»; anything else as it is. */
  @TestVisible
  private static String weekNumber(String isoWeek) {
    String digits = (isoWeek ?? '').substringAfter('-W');
    return digits.isNumeric()
      ? String.valueOf(Integer.valueOf(digits))
      : isoWeek;
  }

  /** The title with the counts, or the plain statement of an empty plan. */
  private static String header(LOBA_AC_PlanoSemana plan) {
    String label = weekLabel(plan);
    if (plan.itens.isEmpty()) {
      return String.format(
        plan.jaMarcadas.isEmpty()
          ? System.Label.LOBA_AC_Plano_Vazio
          : System.Label.LOBA_AC_Plano_VazioMarcado,
        new List<String>{ label }
      );
    }
    Integer visits = plan.visits();
    Integer tasks = plan.tasks();
    return String.format(
        System.Label.LOBA_AC_Plano_Cabecalho,
        new List<String>{
          label,
          count(
            visits,
            System.Label.LOBA_AC_Plano_Visita,
            System.Label.LOBA_AC_Plano_Visitas
          ),
          count(
            tasks,
            System.Label.LOBA_AC_Plano_Tarefa,
            System.Label.LOBA_AC_Plano_Tarefas
          )
        }
      ) + factsNote(plan);
  }

  /** For a week more than 7 days ahead, says the facts are those of the day the plan was built. */
  private static String factsNote(LOBA_AC_PlanoSemana plan) {
    if (
      plan.geradoEm == null ||
      plan.inicio == null ||
      plan.geradoEm.daysBetween(plan.inicio) <= FRESH_DAYS
    ) {
      return '';
    }
    return ' ' +
      String.format(
        System.Label.LOBA_AC_Plano_NotaDados,
        new List<String>{ dayMonth(plan.geradoEm) }
      );
  }

  private static String holidays(LOBA_AC_PlanoSemana plan) {
    List<String> parts = new List<String>();
    for (LOBA_AC_PlanoSemana.Feriado holiday : plan.feriados) {
      parts.add(dayInWords(holiday.dia) + ' (' + holiday.nome + ')');
    }
    return String.join(parts, ', ');
  }

  /** «Segunda 07/12». */
  private static String dayHeader(Date day) {
    return dayInWords(day).capitalize();
  }

  /**
   * «- (1) 10:00 Visita · Cliente — motivo» or «- (4) Ligar · Cliente — motivo»: only a visit shows an hour.
   */
  private static String line(LOBA_AC_PlanoSemana.Item item) {
    String text =
      '- (' +
      item.numero +
      ') ' +
      (item.isVisit() && String.isNotBlank(item.hora) ? item.hora + ' ' : '') +
      item.assunto;
    return String.isBlank(item.motivo) ? text : text + ' — ' + item.motivo;
  }

  /** «- terça 08/12 15:00 · Evento · Cliente», in day and hour order, at most MAX_REMINDERS. */
  private static List<String> reminders(List<LOBA_AC_PlanoSemana.Item> items) {
    List<LOBA_AC_PlanoSemana.Item> sorted = new List<LOBA_AC_PlanoSemana.Item>(
      items
    );
    sorted.sort(new ReminderOrder());
    List<String> lines = new List<String>();
    for (Integer i = 0; i < sorted.size() && i < MAX_REMINDERS; i++) {
      LOBA_AC_PlanoSemana.Item item = sorted[i];
      lines.add(
        '- ' +
          dayInWords(item.dia) +
          (String.isBlank(item.hora) ? '' : ' ' + item.hora) +
          ' · ' +
          item.assunto
      );
    }
    if (sorted.size() > MAX_REMINDERS) {
      lines.add(
        '- ' +
        String.format(
          System.Label.LOBA_AC_Plano_EMais,
          new List<String>{ String.valueOf(sorted.size() - MAX_REMINDERS) }
        )
      );
    }
    return lines;
  }

  /** Day first, then hour (a reminder without an hour comes before the timed ones). */
  private class ReminderOrder implements System.Comparator<LOBA_AC_PlanoSemana.Item> {
    public Integer compare(
      LOBA_AC_PlanoSemana.Item a,
      LOBA_AC_PlanoSemana.Item b
    ) {
      Integer byDay = b.dia.daysBetween(a.dia);
      if (byDay != 0) {
        return byDay > 0 ? 1 : -1;
      }
      return (a.hora ?? '').compareTo(b.hora ?? '');
    }
  }

  /** «A; B; C» or «A; B; … e mais 4». */
  private static String names(List<String> values) {
    if (values.size() <= MAX_NAMES) {
      return String.join(values, '; ');
    }
    List<String> shown = new List<String>();
    for (Integer i = 0; i < MAX_NAMES; i++) {
      shown.add(values[i]);
    }
    return String.join(shown, '; ') +
      ' ' +
      String.format(
        System.Label.LOBA_AC_Plano_EMais,
        new List<String>{ String.valueOf(values.size() - MAX_NAMES) }
      );
  }

  private static String count(Integer value, String one, String many) {
    return String.format(
      value == 1 ? one : many,
      new List<String>{ String.valueOf(value) }
    );
  }

  /** «terça 08/12», as the other actions write a day. */
  private static String dayInWords(Date day) {
    return LOBA_AC_DataHora.weekdayName(day) + ' ' + dayMonth(day);
  }

  private static String dayMonth(Date day) {
    return two(day.day()) + '/' + two(day.month());
  }

  private static String fullDate(Date day) {
    return dayMonth(day) + '/' + day.year();
  }

  private static String two(Integer value) {
    return String.valueOf(value).leftPad(2, '0');
  }
}
