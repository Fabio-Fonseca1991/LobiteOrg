/**
 * The sentences of the action «LOBA AC Anular plano»: counts, the week label, the notes and the refusals. Pure, no
 * queries; every sentence is a Custom Label.
 */
public with sharing class LOBA_AC_AnularPlanoTexto {
  /**
   * The refusal of a token in the action's own words.
   * @param tokenError The error LOBA_PR_Pedido.check returned
   * @return The sentence
   */
  public static String ownWords(String tokenError) {
    if (tokenError == LOBA_PR_Pedido.ERROR_NONE) {
      return System.Label.LOBA_AC_Anular_PedidoNenhum;
    }
    if (tokenError == LOBA_PR_Pedido.ERROR_OTHER_KIND) {
      return System.Label.LOBA_AC_Anular_PedidoOutraCoisa;
    }
    if (tokenError == LOBA_PR_Pedido.ERROR_OTHER_USER) {
      return System.Label.LOBA_AC_Anular_PedidoOutraPessoa;
    }
    return System.Label.LOBA_AC_Anular_PedidoInvalido;
  }

  /**
   * «semana 50 · 07 a 11/12/2026» for a plan week; the week itself when it cannot be read.
   * @param isoWeek The ISO week
   * @return The label
   */
  public static String label(String isoWeek) {
    Date monday = isoWeek == null
      ? null
      : LOBA_AC_PlanoSemana.mondayOfIsoWeek(isoWeek);
    if (monday == null) {
      return String.valueOf(isoWeek);
    }
    LOBA_AC_PlanoSemana stub = new LOBA_AC_PlanoSemana();
    stub.semana = isoWeek;
    stub.inicio = monday;
    List<Integer> days = LOBA_AC_PlanoConfig.workDays();
    stub.fim = monday.addDays(days[days.size() - 1] - 1);
    return LOBA_AC_PlanoSemanaTexto.weekLabel(stub);
  }

  /**
   * «1 visita futura e 2 tarefas».
   * @param events The visits
   * @param tasks The tasks
   * @return The counts
   */
  public static String future(Integer events, Integer tasks) {
    return String.format(
      System.Label.LOBA_AC_Anular_E,
      new List<String>{
        counted(
          events,
          System.Label.LOBA_AC_Anular_VisitaFutura,
          System.Label.LOBA_AC_Anular_VisitasFuturas
        ),
        counted(
          tasks,
          System.Label.LOBA_AC_Plano_Tarefa,
          System.Label.LOBA_AC_Plano_Tarefas
        )
      }
    );
  }

  /**
   * «1 visita e 2 tarefas», leaving out a zero.
   * @param events The visits the rep changed
   * @param tasks The tasks the rep changed
   * @return The counts; at least one of them is above zero
   */
  public static String changed(Integer events, Integer tasks) {
    List<String> parts = new List<String>();
    if (events > 0) {
      parts.add(
        counted(
          events,
          System.Label.LOBA_AC_Plano_Visita,
          System.Label.LOBA_AC_Plano_Visitas
        )
      );
    }
    if (tasks > 0) {
      parts.add(
        counted(
          tasks,
          System.Label.LOBA_AC_Plano_Tarefa,
          System.Label.LOBA_AC_Plano_Tarefas
        )
      );
    }
    return parts.size() == 2
      ? String.format(System.Label.LOBA_AC_Anular_E, parts)
      : parts[0];
  }

  /**
   * Why a week with nothing to cancel has nothing: empty, or only what the rep changed.
   * @param week The ISO week
   * @param changedEvents The visits the rep changed
   * @param changedTasks The tasks the rep changed
   * @return The sentence
   */
  public static String nothing(
    String week,
    Integer changedEvents,
    Integer changedTasks
  ) {
    Integer total = changedEvents + changedTasks;
    if (total == 0) {
      return String.format(
        System.Label.LOBA_AC_Anular_NadaAAnular,
        new List<String>{ label(week) }
      );
    }
    return String.format(
      total == 1
        ? System.Label.LOBA_AC_Anular_SoAlterado
        : System.Label.LOBA_AC_Anular_SoAlterados,
      new List<String>{ label(week), changed(changedEvents, changedTasks) }
    );
  }

  /**
   * «Ficam também 1 visita e 2 tarefas que alteraste depois de agendar.», when he changed any.
   * @param changedEvents The visits the rep changed
   * @param changedTasks The tasks the rep changed
   * @return The note, or '' when he changed nothing
   */
  public static String note(Integer changedEvents, Integer changedTasks) {
    Integer total = changedEvents + changedTasks;
    if (total == 0) {
      return '';
    }
    return String.format(
      total == 1
        ? System.Label.LOBA_AC_Anular_AlteradoUm
        : System.Label.LOBA_AC_Anular_AlteradoVarios,
      new List<String>{ changed(changedEvents, changedTasks) }
    );
  }

  private static String counted(Integer value, String one, String many) {
    return String.format(
      value == 1 ? one : many,
      new List<String>{ String.valueOf(value) }
    );
  }
}
