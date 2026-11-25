/**
 * How a multi-line answer is laid out for the host that shows it.
 *
 * A panel that renders Markdown joins lines that follow each other into one paragraph, so a review of ten lines reaches
 * the user as one block. With the switch LOBA_AC_Config.SUMMARY_AS_LIST on, every line becomes a list item («- ») and
 * the closing request for an OK stands alone after a blank line; the model that repeats the text keeps a list as it
 * is. Off (the default), the text is returned unchanged. The words of a line are never changed.
 */
public with sharing class LOBA_PR_Texto {
  private static final String ITEM = '- ';

  private LOBA_PR_Texto() {
    // Static methods only.
  }

  /**
   * The text as the panel should get it.
   * @param texto An answer, its lines separated by a line break
   * @param terminaNoPedido True when the last line asks for the user's OK (a review that gave a token)
   * @return The same text, or its lines as a list when the switch is on and there are several
   */
  public static String paraPainel(String texto, Boolean terminaNoPedido) {
    if (
      String.isBlank(texto) ||
      !texto.contains('\n') ||
      !LOBA_AC_Config.isOn(LOBA_AC_Config.SUMMARY_AS_LIST)
    ) {
      return texto;
    }
    List<String> lines = new List<String>();
    for (String line : texto.split('\n')) {
      if (String.isNotBlank(line)) {
        lines.add(line.trim());
      }
    }
    String ask = terminaNoPedido == true &&
      lines.size() > 1
      ? lines.remove(lines.size() - 1)
      : null;
    List<String> items = new List<String>();
    for (String line : lines) {
      items.add(line.startsWith(ITEM) ? line : ITEM + line);
    }
    String body = String.join(items, '\n');
    return ask == null ? body : body + '\n\n' + ask;
  }
}
