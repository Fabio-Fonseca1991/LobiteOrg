/**
 * The days a planning request covers: the week's Monday and Sunday, the last configured working day, the first day that
 * can still be planned, today and now. Pure data plus one factory; no queries. It is the filter tokens' source
 * (HOJE, INICIO, FIM) and the one place the week is worked out, shared by the loader, the planner and the actions.
 *
 * @example
 * LOBA_AC_PlanoJanela window = LOBA_AC_PlanoJanela.de(null, false, LOBA_AC_DataHora.localDay(Datetime.now()), Datetime.now());
 */
public with sharing class LOBA_AC_PlanoJanela {
  /** Monday of the plan's week; also the filter token INICIO. */
  public Date segunda;
  /** Sunday of the plan's week: the last day a dated item may fall on. */
  public Date domingo;
  /** Last configured working day of the week (Monday + max(workDays) - 1); also the filter token FIM. */
  public Date fim;
  /** First day that can still be planned: the later of segunda and hoje. */
  public Date primeiroDia;
  /** Today in zone(); also the filter token HOJE. */
  public Date hoje;
  /** Now. */
  public Datetime agora;
  /** pt-PT sentence when the week is over (fim < hoje); null when the window is usable. */
  public String erro;

  /**
   * The window of a request: this week, next week or the week of a requested day (R1).
   * @param pedido A day of the week the rep asked for, already parsed; null for none
   * @param proximaSemana True for next week when no day is given
   * @param hoje Today in zone(); null reads the clock
   * @param agora Now; null reads the clock
   * @return The window; erro filled when the week is over
   */
  public static LOBA_AC_PlanoJanela de(
    Date pedido,
    Boolean proximaSemana,
    Date hoje,
    Datetime agora
  ) {
    LOBA_AC_PlanoJanela window = new LOBA_AC_PlanoJanela();
    window.agora = agora != null ? agora : Datetime.now();
    window.hoje = hoje != null ? hoje : LOBA_AC_DataHora.localDay(window.agora);
    Date base = pedido;
    if (base == null) {
      Boolean pastCutover =
        LOBA_AC_PlanoSemana.weekdayIndex(window.hoje) + 1 >=
        LOBA_AC_PlanoConfig.nextWeekFromDay();
      base = proximaSemana == true || pastCutover
        ? window.hoje.addDays(7)
        : window.hoje;
    }
    List<Integer> days = LOBA_AC_PlanoConfig.workDays();
    window.segunda = LOBA_AC_PlanoSemana.mondayOf(base);
    window.domingo = window.segunda.addDays(6);
    window.fim = window.segunda.addDays(days[days.size() - 1] - 1);
    window.primeiroDia = window.segunda > window.hoje
      ? window.segunda
      : window.hoje;
    if (window.fim < window.hoje) {
      window.erro = String.format(
        System.Label.LOBA_AC_Plano_SemanaPassou,
        new List<String>{ format(window.segunda) }
      );
    }
    return window;
  }

  /** «dd/MM/yyyy», whatever the user's locale. */
  private static String format(Date day) {
    return String.valueOf(day.day()).leftPad(2, '0') +
      '/' +
      String.valueOf(day.month()).leftPad(2, '0') +
      '/' +
      day.year();
  }
}
