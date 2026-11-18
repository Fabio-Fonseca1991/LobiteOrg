/**
 * The rep's validated needs (Quotation Manager, confirmation 1): numbered requirements and a deadline, stored in
 * Opportunity.LOBA_Necessidades_Validadas__c as one requirement per line, "n. função · quantidade · fonte", then
 * "PRAZO dd/mm/aaaa". The agent writes them from the RFP and the notes and the rep corrects them; Apex checks the
 * format, so the product matching (Passo 7, Task 6) can read them back.
 *
 * @example
 * List<LOBA_PR_Necessidades.Requisito> needs = LOBA_PR_Necessidades.parse('1. forno combinado 10 GN · 1 · RFP');
 * Clone of LOBA_Necessidades (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_Necessidades {
  public static final String DEADLINE_PREFIX = 'PRAZO ';
  public static final String SEP = ' · ';
  /** Where a requirement comes from, as stored. */
  public static final List<String> SOURCES = new List<String>{
    'RFP',
    'reunião',
    'comercial'
  };
  private static final Pattern NUMBERED_LINE = Pattern.compile(
    '^\\s*(\\d{1,3})\\s*[.)]\\s*(.+)$'
  );
  private static final Pattern WHOLE_NUMBER = Pattern.compile('^\\d{1,4}$');
  private static final Pattern DATE_TEXT = Pattern.compile(
    '^(\\d{1,2})/(\\d{1,2})/(\\d{4})$'
  );
  private static final String UNKNOWN = '?';

  /** A format the rep or the agent got wrong, in pt-PT, naming the line. */
  public class FormatoException extends Exception {
  }

  /** One requirement. */
  public class Requisito {
    public Integer numero;
    /** What is needed, in the RFP's or the rep's words (e.g. "forno combinado elétrico 10 GN"). */
    public String funcao;
    /** Units; null when unknown ("?"). */
    public Integer quantidade;
    /** RFP, reunião or comercial. */
    public String fonte;
  }

  /**
   * Reads the requirement lines; blank lines and the deadline line are skipped.
   * @param text Needs as the agent or the rep wrote them
   * @return Requirements in order
   * @throws FormatoException When a line isn't "n. função · quantidade · fonte", or there is none
   */
  public static List<Requisito> parse(String text) {
    List<Requisito> needs = new List<Requisito>();
    List<String> lines = (text ?? '').split('\n');
    for (Integer i = 0; i < lines.size(); i++) {
      String line = lines[i].trim();
      if (
        line.length() == 0 || line.toUpperCase().startsWith(DEADLINE_PREFIX)
      ) {
        continue;
      }
      needs.add(requirement(line, i + 1));
    }
    if (needs.isEmpty()) {
      throw new FormatoException('Indica pelo menos um requisito.');
    }
    return needs;
  }

  /**
   * The deadline line, if any.
   * @param text Needs
   * @return The date of "PRAZO dd/mm/aaaa", or null
   * @throws FormatoException When the date can't be read
   */
  public static Date prazo(String text) {
    for (String raw : (text ?? '').split('\n')) {
      String line = raw.trim();
      if (line.toUpperCase().startsWith(DEADLINE_PREFIX)) {
        String written = line.substring(DEADLINE_PREFIX.length()).trim();
        Matcher day = DATE_TEXT.matcher(written);
        if (!day.matches()) {
          throw new FormatoException('A data do PRAZO tem de ser dd/mm/aaaa.');
        }
        Integer d = Integer.valueOf(day.group(1));
        Integer m = Integer.valueOf(day.group(2));
        Integer y = Integer.valueOf(day.group(3));
        // Date.newInstance rolls 31/02 over into March: a date that comes back different doesn't exist.
        Date deadline = m >= 1 &&
          m <= 12 &&
          d >= 1 &&
          d <= 31
          ? Date.newInstance(y, m, d)
          : null;
        if (deadline == null || deadline.day() != d || deadline.month() != m) {
          throw new FormatoException(
            'O PRAZO ' + written + ' não existe no calendário.'
          );
        }
        return deadline;
      }
    }
    return null;
  }

  /**
   * The stored form: renumbered from 1, sources normalised, the deadline last.
   * @param needs Requirements
   * @param deadline Deadline, or null
   * @return Text for LOBA_Necessidades_Validadas__c
   */
  public static String format(List<Requisito> needs, Date deadline) {
    List<String> lines = new List<String>();
    for (Integer i = 0; i < needs.size(); i++) {
      Requisito need = needs[i];
      lines.add(
        (i + 1) +
          '. ' +
          need.funcao +
          SEP +
          (need.quantidade == null
            ? UNKNOWN
            : String.valueOf(need.quantidade)) +
          SEP +
          need.fonte
      );
    }
    if (deadline != null) {
      lines.add(
        DEADLINE_PREFIX +
        LOBA_PR_OpportunityContextFormatter.formatDate(deadline)
      );
    }
    return String.join(lines, '\n');
  }

  private static Requisito requirement(String line, Integer lineNumber) {
    String prefix = 'Linha ' + lineNumber + ': ';
    Matcher numbered = NUMBERED_LINE.matcher(line);
    List<String> parts = numbered.matches()
      ? numbered.group(2).split('·')
      : new List<String>();
    if (parts.size() != 3) {
      throw new FormatoException(
        prefix +
        'escreve «n. função · quantidade · fonte» (ex.: 1. forno combinado · 1 · RFP).'
      );
    }
    Requisito need = new Requisito();
    need.numero = Integer.valueOf(numbered.group(1));
    need.funcao = parts[0].trim();
    String quantity = parts[1].trim();
    if (quantity != UNKNOWN && !WHOLE_NUMBER.matcher(quantity).matches()) {
      throw new FormatoException(
        prefix + 'a quantidade tem de ser um número inteiro ou ?.'
      );
    }
    need.quantidade = quantity == UNKNOWN ? null : Integer.valueOf(quantity);
    if (need.quantidade == 0) {
      throw new FormatoException(
        prefix + 'a quantidade tem de ser 1 ou mais (ou ? se não se sabe).'
      );
    }
    need.fonte = source(parts[2].trim());
    if (need.funcao.length() == 0) {
      throw new FormatoException(prefix + 'falta dizer o que é preciso.');
    }
    if (need.fonte == null) {
      throw new FormatoException(
        prefix + 'a fonte é RFP, reunião ou comercial.'
      );
    }
    return need;
  }

  private static String source(String text) {
    String plain = LOBA_PR_Pesquisa.plain(text);
    for (String known : SOURCES) {
      if (LOBA_PR_Pesquisa.plain(known) == plain) {
        return known;
      }
    }
    return null;
  }
}
