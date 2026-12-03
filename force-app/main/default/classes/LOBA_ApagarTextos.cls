/**
 * The sentences of «LOBA Apagar tarefa ou reunião» (LOBA_ApagarAtividade, LOBA_ApagarRegras) and of «LOBA Tarefas e
 * reuniões marcadas» (LOBA_ConsultarAgenda), in one place. Lobite's
 * classes use no Custom Labels, so they are constants; the wording is the same as the Custom Labels LOBA_AC_Apagar_*
 * of the product package, so both organisations answer alike. A {0}, {1} … is filled with String.format.
 */
public with sharing class LOBA_ApagarTextos {
  public static final String ARTICLE_MEETING;
  public static final String ARTICLE_TASK;
  public static final String SWITCHED_OFF;
  public static final String DETAIL_CLIENT;
  public static final String DETAIL_CONTACT;
  public static final String DETAIL_PLAN;
  public static final String DONE;
  public static final String NO_SUCH_ITEM;
  public static final String GONE;
  public static final String CANDIDATE_LINE;
  public static final String MORE_THAN_TEN;
  public static final String NOTHING_FOUND;
  public static final String NOT_DELETED;
  public static final String NOT_UNDERSTOOD;
  public static final String TOKEN_INVALID;
  public static final String TOKEN_NONE;
  public static final String TOKEN_OTHER_KIND;
  public static final String TOKEN_OTHER_USER;
  public static final String TOO_MANY;
  public static final String WHEN_ALL_DAY;
  public static final String WHEN_MEETING;
  public static final String WHEN_TASK;
  public static final String WHEN_TASK_HOUR;
  public static final String REFUSE_GUESTS;
  public static final String REFUSE_INVITEE_COPY;
  public static final String REFUSE_EMAIL;
  public static final String REFUSE_DONE;
  public static final String REFUSE_CHANGED;
  public static final String REFUSE_NOT_YOURS;
  public static final String REFUSE_PROTECTED;
  public static final String REFUSE_RECURRING;
  public static final String REFUSE_ENDED;
  public static final String SUMMARY;
  public static final String NO_DATE;
  public static final String ASK_WHAT;
  public static final String NOUN_MEETING;
  public static final String NOUN_TASK;
  public static final String SEVERAL_QUESTION;
  public static final String AGENDA_HEADER;
  public static final String AGENDA_MORE;
  public static final String AGENDA_NONE;

  // Assigned when the class loads (not compile-time constants), so the tests that read them run these lines.
  static {
    ARTICLE_MEETING = 'a reunião';
    ARTICLE_TASK = 'a tarefa';
    SWITCHED_OFF = 'Nesta organização não está ligada a capacidade de apagar tarefas e reuniões.';
    DETAIL_CLIENT = 'cliente {0}';
    DETAIL_CONTACT = 'contacto {0}';
    DETAIL_PLAN = 'do plano da semana de {0}';
    DONE = 'Apaguei {0} «{1}». Fica 15 dias na Reciclagem.';
    NO_SUCH_ITEM = 'Não há o item {0} na lista. Diz o número de um item da lista que te mostrei.';
    GONE = 'Já não encontro essa tarefa ou reunião.';
    CANDIDATE_LINE = '{0}. {1} «{2}»: {3}';
    MORE_THAN_TEN = 'Mostro só as {0} primeiras: diz mais um dia, uma hora ou uma palavra para afinar.';
    NOTHING_FOUND = 'Não encontrei nenhuma tarefa ou reunião tua, por fazer, com isso. Diz-me outro dia, outra hora ou outras palavras.';
    NOT_DELETED = 'Não apaguei nada: {0}';
    NOT_UNDERSTOOD = 'Não percebi o dia ou a hora: diz por exemplo «quinta às 10h» ou «30/11».';
    TOKEN_INVALID = 'O pedido para apagar está incompleto ou foi alterado. Diz-me outra vez o que queres apagar.';
    TOKEN_NONE = 'Não há nada preparado para apagar. Diz-me primeiro o que queres apagar.';
    TOKEN_OTHER_KIND = 'Esse pedido era para outra coisa. Diz-me o que queres apagar.';
    TOKEN_OTHER_USER = 'Esse pedido foi preparado por outra pessoa. Pede o teu.';
    TOO_MANY = 'Faço um pedido de cada vez; repete este depois de o primeiro estar tratado.';
    WHEN_ALL_DAY = '{0}, dia inteiro';
    WHEN_MEETING = '{0} às {1}';
    WHEN_TASK = 'para {0}';
    WHEN_TASK_HOUR = 'para {0} às {1}';
    REFUSE_GUESTS = '«{0}» tem outros convidados: apagá-la tirava-a também a eles. Cancela-a no calendário.';
    REFUSE_INVITEE_COPY = '«{0}» é a cópia de uma reunião de outra pessoa: só quem a organizou a pode apagar.';
    REFUSE_EMAIL = '«{0}» é o registo de um email e não o apago aqui.';
    REFUSE_DONE = 'A tarefa «{0}» já está feita: fica no histórico, não a apago.';
    REFUSE_CHANGED = 'Essa tarefa ou reunião mudou desde o resumo, ou já não está ao teu alcance. Pede-me outra vez para a apagar.';
    REFUSE_NOT_YOURS = 'Só posso apagar tarefas e reuniões que são tuas.';
    REFUSE_PROTECTED = 'Não apago «{0}» aqui: é gerido por outro processo; muda-o no registo de onde veio.';
    REFUSE_RECURRING = '«{0}» faz parte de uma série que se repete: apaga-a no calendário, para escolheres se é só esta ou a série toda.';
    REFUSE_ENDED = 'A reunião «{0}» já terminou: fica no histórico, não a apago.';
    SUMMARY = 'Vou apagar {0} «{1}» ({2}). Fica 15 dias na Reciclagem. Confirmas? Responde só «sim».';
    NO_DATE = 'sem data';
    ASK_WHAT = 'O que queres apagar? Diz o número da lista, o dia, a hora, ou o cliente ou o assunto.';
    NOUN_MEETING = 'reunião';
    NOUN_TASK = 'tarefa';
    SEVERAL_QUESTION = 'Encontrei {0} tarefas e reuniões que podem ser essa. Qual queres apagar? Diz só o número.';
    // «LOBA Tarefas e reuniões marcadas» (LOBA_ConsultarAgenda), which lists with the same search.
    AGENDA_HEADER = 'Tarefas e reuniões por fazer ({0}):';
    AGENDA_MORE = 'E mais {0}: diz-me o dia, a semana ou o cliente para ver só essas.';
    AGENDA_NONE = 'Não encontrei nenhuma tarefa por fazer nem reunião por acontecer com isso. Diz-me outro dia, outra semana ou outras palavras.';
  }

  private LOBA_ApagarTextos() {
    // Constants only.
  }
}
