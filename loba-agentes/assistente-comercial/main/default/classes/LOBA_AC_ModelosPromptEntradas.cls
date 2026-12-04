/**
 * Reads the «Name=value» lines the agent sends to LOBA_AC_ModelosPrompt. A line that starts with an input's name and «=»
 * opens that input; a line that does not belongs to the value before it, so a value may hold «=» and several lines. A
 * line that starts with a plain identifier and «=» but names no declared input is reported, never absorbed into the
 * previous value: the agent cannot slip in an input the record does not declare. A value that itself has a line shaped
 * like «word=...» must therefore be written on one line or reworded.
 *
 * @example
 * LOBA_AC_ModelosPromptEntradas read = LOBA_AC_ModelosPromptEntradas.ler('Notas=a\nb\nTom=formal', declared);
 * // read.valores = {Notas => 'a\nb', Tom => 'formal'}
 */
public with sharing class LOBA_AC_ModelosPromptEntradas {
  private static final Pattern IDENTIFIER = Pattern.compile(
    '[A-Za-z][A-Za-z0-9_]*'
  );
  private static final String PREFIX = 'input:';

  /** The values by the declared input's own name. */
  public Map<String, String> valores = new Map<String, String>();
  /** The names written that the template does not declare. */
  public List<String> desconhecidas = new List<String>();

  private LOBA_AC_ModelosPromptEntradas() {
    // Built by ler.
  }

  /**
   * @param text The lines as the agent sent them; may be blank
   * @param declared The inputs the registered template declares
   * @return The values read and the names that are not declared
   */
  public static LOBA_AC_ModelosPromptEntradas ler(
    String text,
    List<LOBA_AC_ModelosPromptRegisto.Entrada> declared
  ) {
    LOBA_AC_ModelosPromptEntradas read = new LOBA_AC_ModelosPromptEntradas();
    Map<String, String> byLower = new Map<String, String>();
    for (LOBA_AC_ModelosPromptRegisto.Entrada input : declared) {
      byLower.put(input.nome.toLowerCase(), input.nome);
    }
    String current;
    for (String raw : (text ?? '').split('\n')) {
      String line = raw.removeEnd('\r');
      String name = nameOf(line);
      if (name != null && byLower.containsKey(name.toLowerCase())) {
        current = byLower.get(name.toLowerCase());
        if (read.valores.containsKey(current)) {
          read.desconhecidas.add(name);
        }
        read.valores.put(current, line.substringAfter('=').trim());
      } else if (name != null) {
        read.desconhecidas.add(name);
      } else if (current != null) {
        read.valores.put(current, read.valores.get(current) + '\n' + line);
      } else if (line.trim() != '') {
        read.desconhecidas.add(line.trim());
      }
    }
    for (String key : read.valores.keySet()) {
      read.valores.put(key, read.valores.get(key).trim());
    }
    return read;
  }

  /** The name a line opens (an identifier before the first «=», without an Input: prefix); null when it opens none. */
  private static String nameOf(String line) {
    if (!line.contains('=')) {
      return null;
    }
    String name = line.substringBefore('=').trim();
    if (name.toLowerCase().startsWith(PREFIX)) {
      name = name.substring(PREFIX.length()).trim();
    }
    return IDENTIFIER.matcher(name).matches() ? name : null;
  }
}
