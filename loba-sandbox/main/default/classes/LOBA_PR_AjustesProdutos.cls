/**
 * The rep's changes to the proposed products, in his words (Quotation Manager, confirmation 2), read by Apex as Passo 6
 * reads dates: «tira o 5», «sem o requisito 3», «requisito 2 com 2», «2: 3», «2 placas», «mais barato 1», «porque 1».
 * Parts are separated by commas, semicolons or « e »; what can't be read comes back to the rep, never guessed.
 * Clone of LOBA_AjustesProdutos (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_AjustesProdutos {
  private static final Pattern REMOVE = Pattern.compile(
    '^(?:tira|tirar|retira|retirar|remove|remover|sem|apaga)\\s+(?:o |a )?(?:requisito |linha )?(\\d{1,3})$'
  );
  private static final Pattern QUANTITY = Pattern.compile(
    '^(?:requisito |linha )?(\\d{1,3})\\s*(?:com|=|:|passa a|para)\\s*(\\d{1,4})(?: unidades?)?$'
  );
  private static final Pattern QUANTITY_BY_WORD = Pattern.compile(
    '^(\\d{1,4})\\s+([a-z][a-z ]*)$'
  );
  private static final Pattern CHEAPER = Pattern.compile(
    '^mais barat[oa]\\s+(?:no |na |o |a |para o |para a )?(?:requisito |linha )?(\\d{1,3})$'
  );
  private static final Pattern WHY = Pattern.compile(
    '^(?:porque|porque e que|justifica)\\s+(?:o |a )?(?:requisito |linha )?(\\d{1,3})$'
  );

  /** What the rep asked for. */
  public class Pedido {
    public Set<Integer> remover = new Set<Integer>();
    /** Requirement number → units. */
    public Map<Integer, Integer> quantidades = new Map<Integer, Integer>();
    public Set<Integer> maisBarato = new Set<Integer>();
    public Set<Integer> porque = new Set<Integer>();
    /** Parts not understood, as he wrote them. */
    public List<String> naoPercebi = new List<String>();
  }

  /**
   * Reads the rep's words.
   * @param words His changes, or blank
   * @param needs The requirements, to find «2 placas» by the requirement's words
   * @return What he asked for
   */
  public static Pedido parse(
    String words,
    List<LOBA_PR_Necessidades.Requisito> needs
  ) {
    Pedido asked = new Pedido();
    if (String.isBlank(words)) {
      return asked;
    }
    for (String raw : words.split('\\s*(?:,|;|\\n|\\s+e\\s+)\\s*')) {
      String part = LOBA_PR_Pesquisa.plain(raw)
        .replaceAll('[.!?«»"]', '')
        .trim();
      if (part.length() == 0) {
        continue;
      }
      if (!read(part, needs, asked)) {
        asked.naoPercebi.add(raw.trim());
      }
    }
    return asked;
  }

  /**
   * The changes in the words parse reads back, without the «porque» (asked once) and what wasn't understood, so the
   * agent passes them with the rep's next change.
   * @param asked What he asked for
   * @return E.g. «tira o 5; requisito 2 com 2; mais barato 1», or blank
   */
  public static String texto(Pedido asked) {
    List<String> parts = new List<String>();
    for (Integer n : sorted(asked.remover)) {
      parts.add('tira o ' + n);
    }
    for (Integer n : sorted(asked.quantidades.keySet())) {
      parts.add('requisito ' + n + ' com ' + asked.quantidades.get(n));
    }
    for (Integer n : sorted(asked.maisBarato)) {
      parts.add('mais barato ' + n);
    }
    return String.join(parts, '; ');
  }

  private static List<Integer> sorted(Set<Integer> numbers) {
    List<Integer> ordered = new List<Integer>(numbers);
    ordered.sort();
    return ordered;
  }

  private static Boolean read(
    String part,
    List<LOBA_PR_Necessidades.Requisito> needs,
    Pedido asked
  ) {
    Matcher m = REMOVE.matcher(part);
    if (m.matches()) {
      asked.remover.add(Integer.valueOf(m.group(1)));
      return true;
    }
    m = QUANTITY.matcher(part);
    if (m.matches()) {
      setQuantity(
        asked,
        Integer.valueOf(m.group(1)),
        Integer.valueOf(m.group(2))
      );
      return true;
    }
    m = CHEAPER.matcher(part);
    if (m.matches()) {
      asked.maisBarato.add(Integer.valueOf(m.group(1)));
      return true;
    }
    m = WHY.matcher(part);
    if (m.matches()) {
      asked.porque.add(Integer.valueOf(m.group(1)));
      return true;
    }
    m = QUANTITY_BY_WORD.matcher(part);
    if (m.matches()) {
      Integer requirement = byWord(m.group(2), needs);
      if (requirement != null) {
        setQuantity(asked, requirement, Integer.valueOf(m.group(1)));
        return true;
      }
    }
    return false;
  }

  /** «Requisito 2 com 0» means take it out, not a 0 € line. */
  private static void setQuantity(
    Pedido asked,
    Integer requirement,
    Integer quantity
  ) {
    if (quantity == 0) {
      asked.remover.add(requirement);
      asked.quantidades.remove(requirement);
    } else {
      asked.quantidades.put(requirement, quantity);
    }
  }

  /** The one requirement whose words include the first word said («2 placas» → the hob). */
  private static Integer byWord(
    String text,
    List<LOBA_PR_Necessidades.Requisito> needs
  ) {
    List<String> said = LOBA_PR_ProdutoPesquisa.tokens(text);
    if (said.isEmpty()) {
      return null;
    }
    Integer found;
    for (LOBA_PR_Necessidades.Requisito need : needs) {
      if (LOBA_PR_ProdutoPesquisa.tokens(need.funcao).contains(said[0])) {
        if (found != null) {
          return null;
        }
        found = need.numero;
      }
    }
    return found;
  }
}
