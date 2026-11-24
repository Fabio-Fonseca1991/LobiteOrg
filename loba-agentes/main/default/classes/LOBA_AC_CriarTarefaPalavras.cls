/**
 * The rep's words for "LOBA Criar tarefa" (LOBA_AC_CriarTarefa): what kind of record and channel they name, the subject
 * the record gets, and whether a name matches the contact he said. Pure text rules, no queries.
 */
public with sharing class LOBA_AC_CriarTarefaPalavras {
  private static final String KIND_TASK = LOBA_AC_PedidoRegisto.KIND_TASK;
  private static final String KIND_MEETING = LOBA_AC_PedidoRegisto.KIND_MEETING;
  private static final String KIND_LOG = LOBA_AC_PedidoRegisto.KIND_LOG;

  private LOBA_AC_CriarTarefaPalavras() {
    // Static methods only.
  }

  /** tarefa, reunião or registo; null when the words say none of them. */
  public static String kindOf(String text) {
    String words = LOBA_AC_Pesquisa.plain(text);
    if (String.isBlank(words)) {
      return null;
    }
    if (
      containsAny(
        words,
        new List<String>{
          'regist',
          'liguei',
          'falei',
          'estive',
          'enviei',
          'visitei',
          'aconteceu',
          'feit'
        }
      )
    ) {
      return KIND_LOG;
    }
    if (
      containsAny(
        words,
        new List<String>{ 'reuni', 'visita', 'encontro', 'evento' }
      )
    ) {
      return KIND_MEETING;
    }
    if (
      containsAny(
        words,
        new List<String>{
          'tarefa',
          // «liga», «ligar», «ligação» («liguei» is a log, read above)
          'liga',
          'telef',
          'chamada',
          'lembr',
          'contactar',
          'enviar',
          'whatsapp',
          'email',
          'mensagem'
        }
      )
    ) {
      return KIND_TASK;
    }
    return null;
  }

  /** Whether the words ask for the soonest time: «o mais cedo possível», «o quanto antes», «assim que possível». */
  public static Boolean asSoonAsPossible(String text) {
    return containsAny(
      LOBA_AC_Pesquisa.plain(text),
      new List<String>{
        'mais cedo',
        'quanto antes',
        'assim que possivel',
        'logo que possivel',
        'mais rapido possivel',
        'asap'
      }
    );
  }

  /** Telefone, WhatsApp, Email or Presencial; null when the words say none. */
  public static String channelOf(String text) {
    String words = LOBA_AC_Pesquisa.plain(text);
    if (containsAny(words, new List<String>{ 'whats' })) {
      return LOBA_AC_PedidoRegisto.CHANNEL_WHATSAPP;
    }
    if (containsAny(words, new List<String>{ 'mail' })) {
      return LOBA_AC_PedidoRegisto.CHANNEL_EMAIL;
    }
    if (
      containsAny(
        words,
        new List<String>{ 'telef', 'telem', 'chamada', 'liga', 'liguei' }
      )
    ) {
      return LOBA_AC_PedidoRegisto.CHANNEL_PHONE;
    }
    if (
      containsAny(
        words,
        new List<String>{ 'presencial', 'visita', 'pessoal', 'estive' }
      )
    ) {
      return LOBA_AC_PedidoRegisto.CHANNEL_IN_PERSON;
    }
    return null;
  }

  private static Boolean containsAny(String words, List<String> parts) {
    for (String part : parts) {
      if (words.contains(part)) {
        return true;
      }
    }
    return false;
  }

  /**
   * Default subject, or the rep's own words with the account: "Ligar a Rui Matos · Grande Real", "Reunião com … · …",
   * "Visita · …", "Chamada com … · …".
   */
  public static String subjectFor(
    String kind,
    String channel,
    String ownWords,
    String contactName,
    String accountName
  ) {
    if (String.isNotBlank(ownWords) && !restatesTheAction(ownWords)) {
      String text = ownWords.normalizeSpace();
      return text.left(1).toUpperCase() +
        text.substring(1) +
        ' · ' +
        accountName;
    }
    String what;
    if (kind == KIND_MEETING) {
      what = channel == LOBA_AC_PedidoRegisto.CHANNEL_IN_PERSON
        ? 'Visita'
        : 'Reunião';
    } else if (kind == KIND_LOG) {
      what = new Map<String, String>{
          LOBA_AC_PedidoRegisto.CHANNEL_PHONE => 'Chamada',
          LOBA_AC_PedidoRegisto.CHANNEL_WHATSAPP => 'WhatsApp',
          LOBA_AC_PedidoRegisto.CHANNEL_EMAIL => 'Email',
          LOBA_AC_PedidoRegisto.CHANNEL_IN_PERSON => 'Visita'
        }
        .get(channel) ?? 'Contacto';
    } else {
      what = new Map<String, String>{
          LOBA_AC_PedidoRegisto.CHANNEL_PHONE => 'Ligar',
          LOBA_AC_PedidoRegisto.CHANNEL_WHATSAPP => 'WhatsApp',
          LOBA_AC_PedidoRegisto.CHANNEL_EMAIL => 'Email',
          LOBA_AC_PedidoRegisto.CHANNEL_IN_PERSON => 'Marcar visita'
        }
        .get(channel) ?? 'Tarefa';
    }
    if (contactName == null || (kind == KIND_MEETING && what == 'Visita')) {
      return what + ' · ' + accountName;
    }
    String link = kind == KIND_TASK &&
      what != 'Tarefa' &&
      what != 'Marcar visita'
      ? ' a '
      : ' com ';
    return what + link + contactName + ' · ' + accountName;
  }

  /**
   * Whether the rep's (or the model's) subject only restates the action ("ligação ao Rui", "reunião com o Nuno",
   * "registo da chamada"): then the clean default subject is better. A concrete action ("enviar catálogo") stays.
   */
  public static Boolean restatesTheAction(String ownWords) {
    String words = LOBA_AC_Pesquisa.plain(ownWords);
    for (
      String start : new List<String>{
        'liga',
        'chamada',
        'telefonar',
        'reuni',
        'visita',
        'contact',
        'regist',
        'whatsapp',
        'mensagem',
        'tarefa'
      }
    ) {
      if (words.startsWith(start)) {
        return true;
      }
    }
    return false;
  }

  /** Every word the rep said is the start of a word of the name ("rui" → "rui matos", "n valente" → "nuno valente"). */
  public static Boolean matchesName(String name, String wanted) {
    List<String> nameWords = name.split(' ');
    for (String word : wanted.split(' ')) {
      Boolean hit = false;
      for (String part : nameWords) {
        hit = hit || part.startsWith(word);
      }
      if (!hit) {
        return false;
      }
    }
    return true;
  }
}
