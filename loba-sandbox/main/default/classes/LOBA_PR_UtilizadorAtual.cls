/**
 * "LOBA Utilizador atual" for both agents: the first name of the user talking to them and the moment (day, part of
 * the day, a weekend or holiday just behind or ahead, the month's last working day), read once per conversation so
 * the agent greets him like a colleague: «Olá, Ricardo! Espero que o fim de semana tenha corrido bem.» The agent
 * writes the words; this only gives it the facts (the panel's welcome message is rendered before any variable is
 * set). Holidays come from the Business Hours "LOBA Portugal" (LOBA_PR_Feriados).
 * Clone of LOBA_UtilizadorAtual (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_UtilizadorAtual {
  private static final List<String> DIAS = new List<String>{
    'segunda-feira',
    'terça-feira',
    'quarta-feira',
    'quinta-feira',
    'sexta-feira',
    'sábado',
    'domingo'
  };
  private static final List<String> MESES = new List<String>{
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro'
  };
  /** Days looked at around today for weekends, holidays and bridges. */
  private static final Integer JANELA = 5;

  /** Now; tests set another instant. */
  @TestVisible
  private static Datetime agora = Datetime.now();

  /**
   * Optional time zone (an agent action needs at least one input).
   */
  public class Request {
    @InvocableVariable(
      label='Fuso horário'
      description='Id do fuso horário, por exemplo Europe/Lisbon; vazio para o do utilizador'
    )
    public String fusoHorario;
  }

  /**
   * The user's name and the moment.
   */
  public class Response {
    @InvocableVariable(
      label='Primeiro nome'
      description='Primeiro nome do utilizador com sessão iniciada; o apelido se não tiver primeiro nome'
    )
    public String primeiroNome;
    @InvocableVariable(
      label='Momento'
      description='Dia, parte do dia (manhã, tarde, noite) e o fim de semana ou feriado que acabou ou vem aí, separados por «;»'
    )
    public String momento;
  }

  /**
   * Reads the name of the user running the agent and the moment in his time zone (or the one asked).
   * @param requests One per call; a blank time zone is the user's
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA PR Utilizador atual'
    description='Devolve o primeiro nome do utilizador com sessão iniciada e o momento (dia, parte do dia, fim de semana ou feriado perto), para o cumprimentar como um colega.'
    category='LOBA'
  )
  public static List<Response> ler(List<Request> requests) {
    String nome = String.isBlank(UserInfo.getFirstName())
      ? UserInfo.getLastName()
      : UserInfo.getFirstName();
    Map<String, String> momentoPorZona = new Map<String, String>();
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      TimeZone zona = request == null || String.isBlank(request.fusoHorario)
        ? UserInfo.getTimeZone()
        : TimeZone.getTimeZone(request.fusoHorario);
      if (!momentoPorZona.containsKey(zona.getID())) {
        momentoPorZona.put(zona.getID(), momento(agora, zona));
      }
      Response response = new Response();
      response.primeiroNome = nome;
      response.momento = momentoPorZona.get(zona.getID());
      responses.add(response);
    }
    return responses;
  }

  /**
   * The moment in words, e.g. «segunda-feira, 2 de novembro; manhã; primeiro dia útil depois do fim de semana».
   * @param instante The instant
   * @param zona The user's time zone
   * @return Facts separated by «; »
   */
  @TestVisible
  private static String momento(Datetime instante, TimeZone zona) {
    Date hoje = Date.valueOf(instante.format('yyyy-MM-dd', zona.getID()));
    Integer hora = Integer.valueOf(instante.format('H', zona.getID()));
    Map<Date, String> feriados = LOBA_PR_Feriados.holidays(
      hoje.addDays(-JANELA),
      hoje.addDays(JANELA)
    );
    List<String> factos = new List<String>{
      DIAS[diaDaSemana(hoje) - 1] +
      ', ' +
      hoje.day() +
      ' de ' +
      MESES[hoje.month() - 1],
      hora < 6 ? 'noite' : hora < 13 ? 'manhã' : hora < 20 ? 'tarde' : 'noite'
    };
    if (!util(hoje, feriados)) {
      factos.add(
        feriados.containsKey(hoje)
          ? 'hoje é feriado (' + feriados.get(hoje) + ')'
          : 'fim de semana'
      );
      return String.join(factos, '; ');
    }
    String antes = folga(hoje, -1, feriados);
    if (antes != null) {
      factos.add('primeiro dia útil depois ' + antes);
    }
    String depois = folga(hoje, 1, feriados);
    if (depois != null) {
      factos.add('último dia útil antes ' + depois);
    }
    if (proximoUtil(hoje, feriados).month() != hoje.month()) {
      factos.add('último dia útil do mês');
    }
    return String.join(factos, '; ');
  }

  /** The days off right before (passo -1) or after (passo 1) a working day, in words; null when there are none. */
  private static String folga(
    Date dia,
    Integer passo,
    Map<Date, String> feriados
  ) {
    List<String> nomes = new List<String>();
    Integer dias = 0;
    Date d = dia.addDays(passo);
    while (dias < JANELA && !util(d, feriados)) {
      if (feriados.containsKey(d)) {
        nomes.add(feriados.get(d));
      }
      dias++;
      d = d.addDays(passo);
    }
    if (dias == 0) {
      return null;
    }
    if (nomes.isEmpty()) {
      return 'do fim de semana';
    }
    String quais = ' (' + String.join(nomes, ', ') + ')';
    return dias == nomes.size()
      ? 'do feriado' + quais
      : 'de um fim de semana prolongado' + quais;
  }

  /** The next working day after a day (at most JANELA days ahead). */
  private static Date proximoUtil(Date dia, Map<Date, String> feriados) {
    Date d = dia.addDays(1);
    for (Integer i = 1; i < JANELA && !util(d, feriados); i++) {
      d = d.addDays(1);
    }
    return d;
  }

  /** Monday to Friday and not a holiday. */
  private static Boolean util(Date dia, Map<Date, String> feriados) {
    return diaDaSemana(dia) <= 5 && !feriados.containsKey(dia);
  }

  /** 1 for Monday to 7 for Sunday. */
  private static Integer diaDaSemana(Date dia) {
    return Integer.valueOf(
      Datetime.newInstanceGmt(dia, Time.newInstance(12, 0, 0, 0)).formatGmt('u')
    );
  }
}
