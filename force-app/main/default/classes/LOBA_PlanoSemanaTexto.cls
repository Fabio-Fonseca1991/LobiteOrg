/**
 * The week plan as the rep reads it in the Agentforce panel (pt-PT), short: a header with the counts and holidays,
 * then each day with its region, its numbered visits by time and its tasks, one line each, and at the end what was
 * left out. The full why of each item goes into its event or task (LOBA_PlanoSemana.Item.detalhe). The numbers are
 * the ones the rep uses to adjust the plan ("tira a 3").
 *
 * @example
 * String text = LOBA_PlanoSemanaTexto.summary(plan);
 * String label = LOBA_PlanoSemanaTexto.weekLabel(plan); // "semana 43 · 19 a 23/10/2026"
 */
public with sharing class LOBA_PlanoSemanaTexto {
  private static final List<String> WEEKDAYS = new List<String>{
    'Segunda',
    'Terça',
    'Quarta',
    'Quinta',
    'Sexta',
    'Sábado',
    'Domingo'
  };
  /** Plans for a week starting within this many days read today's facts without a note. */
  private static final Integer FRESH_DAYS = 7;
  /** Names listed in "already planned" and "did not fit" before "e mais N". */
  private static final Integer MAX_NAMES = 6;

  private LOBA_PlanoSemanaTexto() {
    // Static methods only.
  }

  /**
   * The plan as text.
   * @param plan The plan
   * @return Header, days with their items, and what was left out
   */
  public static String summary(LOBA_PlanoSemana plan) {
    List<String> lines = new List<String>{ header(plan) };
    if (!plan.feriados.isEmpty()) {
      lines.add('Feriados, sem nada marcado: ' + holidays(plan) + '.');
    }
    Date current = null;
    for (LOBA_PlanoSemana.Item item : plan.itens) {
      if (item.dia != current) {
        current = item.dia;
        lines.add('');
        lines.add(dayHeader(plan, current));
      }
      lines.add(line(item));
    }
    if (!plan.jaMarcadas.isEmpty()) {
      lines.add('');
      lines.add(
        'Já têm algo marcado esta semana (fora do plano): ' +
          names(plan.jaMarcadas) +
          '.'
      );
    }
    if (!plan.naoCabem.isEmpty()) {
      lines.add('');
      lines.add(
        'Não couberam (máximo ' +
          LOBA_PlaneadorSemana.MAX_TASKS_PER_DAY +
          ' tarefas por dia): ' +
          names(plan.naoCabem) +
          '.'
      );
    }
    return String.join(lines, '\n');
  }

  /**
   * The plan's week as the rep reads it.
   * @param plan The plan
   * @return E.g. "semana 43 · 19 a 23/10/2026"
   */
  public static String weekLabel(LOBA_PlanoSemana plan) {
    return 'semana ' +
      weekNumber(plan.semana) +
      ' · ' +
      period(plan.inicio, plan.fim);
  }

  /**
   * A period as the rep reads it: "19 a 23/10/2026", "28/09 a 02/10/2026" or "28/12/2026 a 01/01/2027".
   * @param fromDay First day
   * @param toDay Last day
   * @return The period
   */
  public static String period(Date fromDay, Date toDay) {
    String last = LOBA_OpportunityContextFormatter.formatDate(toDay);
    if (fromDay.year() != toDay.year()) {
      return LOBA_OpportunityContextFormatter.formatDate(fromDay) +
        ' a ' +
        last;
    }
    if (fromDay.month() != toDay.month()) {
      return shortDate(fromDay) + ' a ' + last;
    }
    return String.valueOf(fromDay.day()).leftPad(2, '0') + ' a ' + last;
  }

  /** "2026-W43" → "43"; anything else as it is. */
  @TestVisible
  private static String weekNumber(String isoWeek) {
    String digits = (isoWeek ?? '').substringAfter('-W');
    return digits.isNumeric()
      ? String.valueOf(Integer.valueOf(digits))
      : isoWeek;
  }

  /** "Plano da semana 43 · 19 a 23/10/2026: 11 visitas e 13 tarefas." */
  private static String header(LOBA_PlanoSemana plan) {
    String title = 'Plano da ' + weekLabel(plan);
    if (plan.itens.isEmpty()) {
      return title +
        ': nada novo a planear. ' +
        (plan.jaMarcadas.isEmpty()
          ? 'Não tens oportunidades abertas em risco Alto ou Médio, nem a fechar até sexta.'
          : 'As oportunidades que precisam de ti já têm algo marcado esta semana.');
    }
    return title +
      ': ' +
      count(plan.visits(), 'visita', 'visitas') +
      ' e ' +
      count(plan.tasks(), 'tarefa', 'tarefas') +
      '.' +
      factsNote(plan);
  }

  /** For a week more than 7 days ahead, says the facts are those of the day the plan was built. */
  private static String factsNote(LOBA_PlanoSemana plan) {
    if (
      plan.geradoEm == null ||
      plan.geradoEm.daysBetween(plan.inicio) <= FRESH_DAYS
    ) {
      return '';
    }
    return ' Feito com os dados de ' +
      shortDate(plan.geradoEm) +
      ': até lá, o risco e as datas podem mudar.';
  }

  private static String holidays(LOBA_PlanoSemana plan) {
    List<String> parts = new List<String>();
    for (LOBA_PlanoSemana.Feriado holiday : plan.feriados) {
      parts.add(
        weekday(holiday.dia).toLowerCase() +
          ' ' +
          shortDate(holiday.dia) +
          ' (' +
          holiday.nome +
          ')'
      );
    }
    return String.join(parts, ', ');
  }

  /** "Segunda 19/10 · Algarve" (the region of the day's visits; none for a day of tasks only). */
  private static String dayHeader(LOBA_PlanoSemana plan, Date day) {
    String header = weekday(day) + ' ' + shortDate(day);
    for (LOBA_PlanoSemana.Item item : plan.itens) {
      if (item.dia == day && item.isVisit() && item.regiao != null) {
        return header + ' · ' + item.regiao;
      }
    }
    return header;
  }

  /**
   * "- (1) 10:00 Visita · Grande Real … — Alto 60, …" or "- (4) Ligar a … — …" (a line without a time is a task).
   * A bullet with the number in brackets, not "4. ": the agent's answer is Markdown, where a numbered list that
   * doesn't start at 1 runs into the day line and a rendered list loses its numbers.
   */
  private static String line(LOBA_PlanoSemana.Item item) {
    String text =
      '- (' +
      item.numero +
      ') ' +
      (item.isVisit() ? item.hora + ' ' : '') +
      item.assunto;
    return String.isBlank(item.motivo) ? text : text + ' — ' + item.motivo;
  }

  /** "A; B; C" or "A; B; … e mais 4". */
  private static String names(List<String> values) {
    if (values.size() <= MAX_NAMES) {
      return String.join(values, '; ');
    }
    List<String> shown = new List<String>();
    for (Integer i = 0; i < MAX_NAMES; i++) {
      shown.add(values[i]);
    }
    return String.join(shown, '; ') + ' e mais ' + (values.size() - MAX_NAMES);
  }

  private static String weekday(Date day) {
    return WEEKDAYS[LOBA_PlanoSemana.weekdayIndex(day)];
  }

  private static String shortDate(Date day) {
    return LOBA_OpportunityContextFormatter.formatDate(day).left(5);
  }

  private static String count(Integer value, String one, String many) {
    return value + ' ' + (value == 1 ? one : many);
  }
}
