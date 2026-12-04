/**
 * Agent action «LOBA AC Planear semana»: the rep's week plan, built from the configured sources and saved nowhere. It
 * returns the plan as text for the rep (numbered) and as JSON for «LOBA AC Agendar semana», which creates the events
 * and tasks only after the rep's OK. Given the previous plan and item numbers («3, 7»), it takes those items out
 * instead and reads nothing.
 *
 * The planner is dormant until the setting Capacidade_Planeador is on: off, every request is answered with that and
 * nothing is read. The week is the rep's to name (a day of it) or, without one, this week or, from the configured
 * weekday on, the next (LOBA_AC_PlanoJanela). The sources are rows of LOBA_Fonte_Plano__mdt (LOBA_AC_PlanoFontes), the
 * rest of what the plan reads is LOBA_AC_PlanoFactos and the rules are LOBA_AC_PlaneadorSemana. Everything is read in
 * user mode, so the plan holds only what the rep may see.
 *
 * @example
 * «Organiza a minha semana» → no inputs
 * «Tira a 3 e a 7» → remover «3, 7», planoAnterior = the plan JSON returned before
 */
public with sharing class LOBA_AC_PlanearSemana {
  /** Each request reads one row query per source plus a few more, so a call answers only this many. */
  private static final Integer MAX_REQUESTS = 3;

  /**
   * Which week, or which items to take out of the previous plan.
   */
  public class Request {
    /** Text, not Date: the agent sends «» for «no day», which an Apex Date input refuses. */
    @InvocableVariable(
      label='Dia da semana'
      description='Um dia da semana a planear, nas palavras do comercial (30 de novembro, 30/11, 2026-11-30); vazio para esta semana (a partir do dia configurado, a próxima)'
    )
    public String inicio;
    @InvocableVariable(
      label='Próxima semana'
      description='Verdadeiro para planear a próxima semana sem indicar um dia'
    )
    public Boolean proximaSemana;
    @InvocableVariable(
      label='Remover'
      description='Números dos itens a tirar do plano anterior, por exemplo «3, 7»; vazio para um plano novo'
    )
    public String remover;
    @InvocableVariable(
      label='Plano anterior'
      description='O plano (JSON) devolvido antes por esta ação, para lhe tirar itens'
    )
    public String planoAnterior;
  }

  /**
   * The plan, or why there is none.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(
      label='Erro'
      description='Mensagem para o comercial quando não há plano'
    )
    public String erro = '';
    @InvocableVariable(
      label='Resumo'
      description='O plano por dia, com os itens numerados, hora e motivo'
    )
    public String resumo = '';
    @InvocableVariable(
      label='Plano'
      description='Escondido: o plano em JSON, para ajustar ou agendar depois do OK do comercial'
    )
    public String plano = '';
    @InvocableVariable(label='Visitas')
    public Integer visitas = 0;
    @InvocableVariable(label='Tarefas')
    public Integer tarefas = 0;
  }

  /**
   * Builds or adjusts the week plan of the running user.
   * @param requests Week, or items to take out of a previous plan
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA AC Planear semana'
    description='Prepara o plano da semana do comercial sem gravar nada: visitas, chamadas, mensagens e tarefas vindas das fontes configuradas, por prioridade, com as datas fixas primeiro. Também tira itens de um plano anterior.'
    category='LOBA'
  )
  public static List<Response> planear(List<Request> requests) {
    Boolean enabled = LOBA_AC_PlanoConfig.enabled();
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      if (!enabled) {
        responses.add(failure(System.Label.LOBA_AC_Plano_Desligado));
      } else if (responses.size() >= MAX_REQUESTS) {
        responses.add(failure(System.Label.LOBA_AC_Plano_PedidosDemais));
      } else if (String.isNotBlank(request.remover)) {
        responses.add(adjust(request));
      } else {
        responses.add(build(request));
      }
    }
    return responses;
  }

  /** A new plan for the week the request names. */
  private static Response build(Request request) {
    Datetime now = Datetime.now();
    Date today = LOBA_AC_DataHora.localDay(now);
    Date requested;
    try {
      requested = LOBA_AC_DataHora.parseDay(
        request.inicio,
        today,
        LOBA_AC_DataHora.Direction.FUTURE
      );
    } catch (TypeException e) {
      return failure(
        String.format(
          System.Label.LOBA_AC_Plano_DiaInvalido,
          new List<String>{ request.inicio }
        )
      );
    }
    LOBA_AC_PlanoJanela window = LOBA_AC_PlanoJanela.de(
      requested,
      request.proximaSemana,
      today,
      now
    );
    if (window.erro != null) {
      return failure(window.erro);
    }
    try {
      LOBA_AC_PlanoFontes.Resultado sources = LOBA_AC_PlanoFontes.carregar(
        window
      );
      return success(
        LOBA_AC_PlaneadorSemana.planear(
          LOBA_AC_PlanoFactos.carregar(window, sources)
        )
      );
    } catch (Exception e) {
      return failure(
        String.format(
          System.Label.LOBA_AC_Plano_FalhaPreparar,
          new List<String>{ e.getMessage() }
        )
      );
    }
  }

  /** Takes items out of the previous plan; reads nothing. */
  private static Response adjust(Request request) {
    if (String.isBlank(request.planoAnterior)) {
      return failure(System.Label.LOBA_AC_Plano_SemPlanoAnterior);
    }
    LOBA_AC_PlanoSemana plan;
    try {
      plan = LOBA_AC_PlanoSemana.fromJson(request.planoAnterior);
    } catch (Exception e) {
      // JSONException, or the NullPointerException of the text «null»
      return failure(System.Label.LOBA_AC_Plano_PlanoInvalido);
    }
    Set<Integer> numbers = numbersIn(request.remover);
    if (numbers.isEmpty()) {
      return failure(System.Label.LOBA_AC_Plano_SemNumeros);
    }
    List<Integer> unknown = plan.unknownNumbers(numbers);
    if (!unknown.isEmpty()) {
      return failure(
        String.format(
          unknown.size() == 1
            ? System.Label.LOBA_AC_Plano_ItemDesconhecido
            : System.Label.LOBA_AC_Plano_ItensDesconhecidos,
          new List<String>{
            String.join(unknown, ', '),
            String.valueOf(plan.itens.size())
          }
        )
      );
    }
    plan.remove(numbers);
    return success(plan);
  }

  /** The whole numbers in a text («3, 7 e 10» gives 3, 7, 10). */
  @TestVisible
  private static Set<Integer> numbersIn(String text) {
    Set<Integer> numbers = new Set<Integer>();
    Matcher digits = Pattern.compile('\\d{1,9}').matcher(text ?? '');
    while (digits.find()) {
      numbers.add(Integer.valueOf(digits.group()));
    }
    return numbers;
  }

  private static Response success(LOBA_AC_PlanoSemana plan) {
    Response response = new Response();
    response.sucesso = true;
    response.resumo = LOBA_AC_PlanoSemanaTexto.summary(plan);
    response.plano = plan.toJson();
    response.visitas = plan.visits();
    response.tarefas = plan.tasks();
    return response;
  }

  private static Response failure(String message) {
    Response response = new Response();
    response.erro = message;
    return response;
  }
}
