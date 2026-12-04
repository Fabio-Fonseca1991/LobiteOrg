/**
 * Agent action «LOBA AC Tarefas e reuniões marcadas»: the rep's open tasks and his meetings not yet ended, of a day, a
 * week, a client or all of them, numbered, so a following «apaga o 2» or «passa o 2 para quinta» can take the number
 * (lista, in the shape of the week status). Read-only, in user mode, with the delete's search (LOBA_AC_AgendaProcura):
 * the same words find the same records, from Apagar_Janela_Dias days before today to as many after, at most 10 shown.
 *
 * Custom Apex because the standard Query Records found none of a rep's tasks (a draft agent, 2026-11-29: «my Tasks for
 * tomorrow», «my Tasks for next week» and «My tasks and meetings for Monday» came back empty while he had a task due
 * the next day), and the week status only covers the current week (on a weekend, the one that is ending). Without it
 * the agent answered «não tens tarefas» from the week plan, and once listed a task through the delete. It has no
 * switch of its own: like the week status, it only reads what the rep may already see.
 *
 * @example
 * dia «amanhã» → «Tarefas e reuniões por fazer (1):\n1. tarefa «Ligar ao Hotel Sol»: para segunda 30/11, cliente Hotel Sol»
 */
public with sharing class LOBA_AC_ConsultarAgenda {
  private static final Integer MAX_SHOWN = 10;
  /** Each request costs a few queries, so a call answers only this many. */
  private static final Integer MAX_REQUESTS = 5;

  /**
   * What to list; nothing said lists everything open.
   */
  public class Request {
    @InvocableVariable(
      label='Tipo'
      description='tarefa ou reunião, nas palavras do comercial (opcional)'
    )
    public String tipo;
    @InvocableVariable(
      label='Dia'
      description='O dia (hoje, amanhã, quinta, 30/11) ou a semana (esta semana, próxima semana) nas palavras do comercial (opcional)'
    )
    public String dia;
    @InvocableVariable(
      label='Palavras'
      description='Palavras do cliente, do contacto ou do assunto (opcional)'
    )
    public String palavras;
  }

  /**
   * The numbered tasks and meetings, or that there is none.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro = '';
    @InvocableVariable(
      label='Resumo'
      description='As tarefas e reuniões encontradas, numeradas, ou que não há nenhuma'
    )
    public String resumo = '';
    @InvocableVariable(
      label='Lista'
      description='Escondido: os itens numerados, para o número que o comercial disser a seguir'
    )
    public String lista = '';
  }

  /**
   * Lists the rep's tasks and meetings.
   * @param requests One list each
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA AC Tarefas e reuniões marcadas'
    description='Lista as tarefas por fazer e as reuniões por acontecer do comercial, de um dia, de uma semana, de um cliente ou todas, numeradas. Só lê.'
    category='LOBA'
  )
  public static List<Response> consultar(List<Request> requests) {
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      Response response = new Response();
      if (responses.size() >= MAX_REQUESTS) {
        response.erro = System.Label.LOBA_AC_Apagar_PedidosDemais;
      } else {
        answer(request, response);
      }
      responses.add(response);
    }
    return responses;
  }

  private static void answer(Request request, Response response) {
    Datetime now = Datetime.now();
    Date today = LOBA_AC_DataHora.localDay(now);
    LOBA_AC_ApagarRegras.Criteria wanted;
    try {
      wanted = LOBA_AC_ApagarRegras.criteria(
        request.tipo,
        request.dia,
        null,
        request.palavras,
        today
      );
    } catch (TypeException e) {
      response.erro = System.Label.LOBA_AC_Apagar_NaoPercebi;
      return;
    }
    List<SObject> found = LOBA_AC_AgendaProcura.find(wanted, now, today);
    response.sucesso = true;
    if (found.isEmpty()) {
      response.resumo = System.Label.LOBA_AC_Agenda_Nenhuma;
      return;
    }
    LOBA_AC_AgendaProcura.Numbered shown = LOBA_AC_AgendaProcura.numbered(
      found,
      now,
      today,
      MAX_SHOWN
    );
    List<String> lines = new List<String>{
      String.format(
        System.Label.LOBA_AC_Agenda_Cabecalho,
        new List<String>{ String.valueOf(found.size()) }
      )
    };
    lines.addAll(shown.lines);
    if (found.size() > MAX_SHOWN) {
      lines.add(
        String.format(
          System.Label.LOBA_AC_Agenda_Mais,
          new List<String>{ String.valueOf(found.size() - MAX_SHOWN) }
        )
      );
    }
    response.resumo = String.join(lines, '\n');
    response.lista = shown.lista;
  }
}
