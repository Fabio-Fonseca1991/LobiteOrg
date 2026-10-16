/**
 * The week plan as the rep reads it (pt-PT): a header with the counts and holidays, then each day with its region,
 * its numbered visits by time and its tasks (one bullet each), and at the end the deals left out. The numbers are the ones the rep uses
 * to adjust the plan ("tira a 3").
 *
 * @example
 * String text = LOBA_PlanoSemanaTexto.summary(plan);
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
        'Fora do plano porque já têm tarefa ou reunião esta semana: ' +
          String.join(plan.jaMarcadas, '; ') +
          '.'
      );
    }
    if (!plan.naoCabem.isEmpty()) {
      lines.add('');
      lines.add(
        'Não couberam (máximo ' +
          LOBA_PlaneadorSemana.MAX_TASKS_PER_DAY +
          ' tarefas por dia): ' +
          String.join(plan.naoCabem, '; ') +
          '.'
      );
    }
    return String.join(lines, '\n');
  }

  /** "Plano da semana de 19/10 a 23/10/2026 (2026-W43): 9 visitas e 13 tarefas." */
  private static String header(LOBA_PlanoSemana plan) {
    String period =
      'de ' +
      shortDate(plan.inicio) +
      ' a ' +
      LOBA_OpportunityContextFormatter.formatDate(plan.fim) +
      ' (' +
      plan.semana +
      ')';
    if (plan.itens.isEmpty()) {
      return 'Plano da semana ' +
        period +
        ': nada a planear. Não tens oportunidades abertas em risco Alto ou Médio, nem a fechar até sexta, que não tenham já tarefa ou reunião marcada.';
    }
    return 'Plano da semana ' +
      period +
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
   * "- (1) 10:00 Visita · Grande Real … — Alto 60, …" or "- (4) Tarefa · Ligar a … — …". A bullet with the number in
   * brackets, not "4. ": the agent's answer is Markdown, where a numbered list that doesn't start at 1 runs into the
   * day line and a rendered list loses its numbers.
   */
  private static String line(LOBA_PlanoSemana.Item item) {
    String text = '- (' + item.numero + ') ';
    if (item.isVisit()) {
      text +=
        item.hora +
        ' ' +
        item.assunto +
        (item.prospecao == true ? ' (prospeção)' : '');
    } else {
      text += 'Tarefa · ' + item.assunto;
    }
    return String.isBlank(item.motivo) ? text : text + ' — ' + item.motivo;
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
