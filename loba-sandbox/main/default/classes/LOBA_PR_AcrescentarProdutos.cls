/**
 * Adding to a proposal that already has products (Quotation Manager, 2026-11-03): «acrescenta o contrato de
 * assistência Premium» after the quote was presented or denied. The deal's current lines stay as the client saw them
 * (only the gift, installation and transport are worked out again), the new items are numbered after the saved needs,
 * and "LOBA Gravar produtos" appends them to the saved needs with the lines, after the rep's OK: nothing is saved
 * before it.
 * Clone of LOBA_AcrescentarProdutos (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_AcrescentarProdutos {
  public static final String ERROR_NOT_IN_PRICE_BOOK = 'Estas linhas da proposta atual já não estão na tabela de preços: ';
  private static final String GIFT = LOBA_PR_OfertaQuimico.GIFT;
  private static final Set<String> WORKED_OUT = new Set<String>{
    LOBA_PR_Quantidades.INSTALLATION,
    LOBA_PR_Quantidades.TRANSPORT
  };
  private static final String UNKNOWN_QUANTITY = '?';
  private static final String REP = 'comercial';

  private LOBA_PR_AcrescentarProdutos() {
    // Static methods only.
  }

  /** What a proposal starts from: the current lines kept (when adding) and the needs, saved then added. */
  public class Inicio {
    public List<LOBA_PR_Quantidades.Linha> linhas = new List<LOBA_PR_Quantidades.Linha>();
    public List<LOBA_PR_Necessidades.Requisito> necessidades = new List<LOBA_PR_Necessidades.Requisito>();
    /** The new requirements, numbered after the saved needs. */
    public List<LOBA_PR_Necessidades.Requisito> acrescentadas = new List<LOBA_PR_Necessidades.Requisito>();
    /** Every item the rep added, as he said them (also the ones said again), for the next call. */
    public List<LOBA_PR_Necessidades.Requisito> ditas = new List<LOBA_PR_Necessidades.Requisito>();
    /** The saved requirements he said again: proposed again when no current line answers them. */
    public Set<Integer> repetidas = new Set<Integer>();
    /** The requirements of the items said in this call: an earlier «tira o N» no longer takes them out. */
    public Set<Integer> agora = new Set<Integer>();
    /** The number of the first added requirement (one after the saved needs). */
    public Integer primeiraAcrescentada = 1;
    /** Why there is no proposal, or null. */
    public String erro;

    /**
     * The requirements to match with products: all of them on a deal without lines, else only the added ones and the
     * saved ones said again (another saved requirement with no current line was taken out before, so it stays out).
     * @return Requirements in order
     */
    public List<LOBA_PR_Necessidades.Requisito> aPropor() {
      if (linhas.isEmpty()) {
        return necessidades;
      }
      Set<Integer> answered = new Set<Integer>();
      for (LOBA_PR_Quantidades.Linha line : linhas) {
        answered.add(line.requisito);
      }
      List<LOBA_PR_Necessidades.Requisito> open = new List<LOBA_PR_Necessidades.Requisito>();
      for (LOBA_PR_Necessidades.Requisito need : necessidades) {
        if (
          need.numero >= primeiraAcrescentada ||
          (repetidas.contains(need.numero) && !answered.contains(need.numero))
        ) {
          open.add(need);
        }
      }
      return open;
    }

    /**
     * A requirement by its number.
     * @param n The number
     * @return The requirement, or null
     */
    public LOBA_PR_Necessidades.Requisito numero(Integer n) {
      for (LOBA_PR_Necessidades.Requisito need : necessidades) {
        if (need.numero == n) {
          return need;
        }
      }
      return null;
    }
  }

  /**
   * What the proposal of a deal starts from.
   * @param c The deal's proposal context (deal with its lines, price book)
   * @param adding True to keep the current lines (adding, or after adding)
   * @param earlier The items already added in this proposal, as texto returned them
   * @param added The rep's new items: «função · quantidade · fonte», one per line
   * @return The start, or its error
   */
  public static Inicio inicio(
    LOBA_PR_PropostaContexto.Contexto c,
    Boolean adding,
    String earlier,
    String added
  ) {
    Inicio start = new Inicio();
    Opportunity deal = c.deal;
    if (String.isBlank(deal.LOBA_Necessidades_Validadas__c) && !adding) {
      start.erro = deal.OpportunityLineItems.isEmpty()
        ? LOBA_PR_ProporProdutos.ERROR_NO_NEEDS
        : LOBA_PR_ProporProdutos.ERROR_NO_NEEDS_LINES;
      return start;
    }
    if (adding) {
      List<String> missing = keep(start, deal, c.catalogo);
      if (!missing.isEmpty()) {
        start.erro =
          ERROR_NOT_IN_PRICE_BOOK +
          String.join(missing, ', ') +
          '. Muda-as na oportunidade antes de acrescentar.';
        return start;
      }
    }
    try {
      start.necessidades = gravadas(deal);
      start.primeiraAcrescentada = start.necessidades.size() + 1;
      Itens items = itens(start.necessidades, earlier, added);
      start.acrescentadas = items.novas;
      start.ditas = items.ditas;
      start.repetidas = items.repetidas;
      start.agora = items.agora;
    } catch (LOBA_PR_Necessidades.FormatoException e) {
      start.erro = 'As necessidades não se leem: ' + e.getMessage();
      return start;
    }
    start.necessidades.addAll(start.acrescentadas);
    if (start.necessidades.isEmpty() && start.linhas.isEmpty()) {
      start.erro = LOBA_PR_ProporProdutos.ERROR_NO_NEEDS;
    }
    return start;
  }

  /**
   * A kept line as the products list shows it, «(1) forno … → Forno … · 1 (proposta atual) · 17 800 €»; «requisito N
   * com Q» changes its quantity, never its product; «mais barato N» and «porque N» answer for it too.
   * @param line The kept line (its quantity may change)
   * @param start The proposal's start, for the line's requirement
   * @param asked The rep's changes
   * @param catalogue The price book, for a cheaper product
   * @param facts The kitchen's facts, for a cheaper product
   * @return The text lines
   */
  public static List<String> mantida(
    LOBA_PR_Quantidades.Linha line,
    Inicio start,
    LOBA_PR_AjustesProdutos.Pedido asked,
    List<PricebookEntry> catalogue,
    LOBA_PR_ProdutosRegras.Facts facts
  ) {
    Integer n = line.requisito;
    if (n != null && asked.quantidades.containsKey(n)) {
      line.quantidade = asked.quantidades.get(n);
      line.fonte = REP;
      line.descricao = 'Requisito ' + n + LOBA_PR_Necessidades.SEP + REP;
    }
    LOBA_PR_Necessidades.Requisito need = n == null ? null : start.numero(n);
    List<String> out = new List<String>{
      '- ' +
      (need == null ? '' : '(' + n + ') ' + need.funcao + ' → ') +
      line.entrada.Product2.Name +
      ' · ' +
      line.quantidade +
      ' (' +
      (line.fonte == REP ? REP : 'proposta atual') +
      ') · ' +
      LOBA_PR_OpportunityContextFormatter.formatMoney(
        line.entrada.UnitPrice * line.quantidade
      )
    };
    if (n != null && asked.maisBarato.contains(n)) {
      LOBA_PR_CorresponderProdutos.Alternativa cheaper = LOBA_PR_CorresponderProdutos.alternativa(
        line.entrada,
        catalogue,
        facts
      );
      out.add(
        '  mais barato: ' +
        (cheaper.produto == null ? 'nenhum' : cheaper.diferencas)
      );
    }
    if (n != null && asked.porque.contains(n)) {
      out.add(
        'PORQUÊ (' +
          n +
          ') ' +
          line.entrada.Product2.Name +
          ': já está na proposta atual'
      );
    }
    return out;
  }

  /** The items the rep added: the new requirements, the saved ones he said again, and all of them as said. */
  public class Itens {
    public List<LOBA_PR_Necessidades.Requisito> novas = new List<LOBA_PR_Necessidades.Requisito>();
    public Set<Integer> repetidas = new Set<Integer>();
    public List<LOBA_PR_Necessidades.Requisito> ditas = new List<LOBA_PR_Necessidades.Requisito>();
    /** The requirement numbers of the items said in this call: they override an earlier «tira o N». */
    public Set<Integer> agora = new Set<Integer>();
  }

  /**
   * The items the rep added, against the saved needs: one said in a saved requirement's words (taken out before,
   * wanted again) keeps that requirement instead of a second one; one said twice counts once; the others are numbered
   * after the saved needs.
   * @param saved The saved needs
   * @param earlier The items already added in this proposal, as texto returned them
   * @param added The rep's new items
   * @return The items
   * @throws LOBA_PR_Necessidades.FormatoException When an item can't be read
   */
  public static Itens itens(
    List<LOBA_PR_Necessidades.Requisito> saved,
    String earlier,
    String added
  ) {
    Itens result = new Itens();
    Map<String, Integer> byWords = new Map<String, Integer>();
    for (LOBA_PR_Necessidades.Requisito need : saved) {
      byWords.put(LOBA_PR_Pesquisa.plain(need.funcao), need.numero);
    }
    Set<String> taken = new Set<String>();
    for (LOBA_PR_Necessidades.Requisito item : novas(earlier, added, 0)) {
      String words = LOBA_PR_Pesquisa.plain(item.funcao);
      if (!taken.add(words)) {
        continue;
      }
      Integer known = byWords.get(words);
      if (known == null) {
        item.numero = saved.size() + result.novas.size() + 1;
        result.novas.add(item);
        byWords.put(words, item.numero);
      } else {
        result.repetidas.add(known);
      }
      result.ditas.add(item);
    }
    for (LOBA_PR_Necessidades.Requisito item : novas(null, added, 0)) {
      result.agora.add(byWords.get(LOBA_PR_Pesquisa.plain(item.funcao)));
    }
    return result;
  }

  /**
   * The items to add, numbered after the saved needs: «função · quantidade · fonte», one per line (a number or a dash
   * in front is ignored; without quantity it is ?, without source comercial).
   * @param earlier The items already added in this proposal, as texto returned them
   * @param added The rep's new items
   * @param after How many needs are saved
   * @return The new requirements, numbered from after + 1
   * @throws LOBA_PR_Necessidades.FormatoException When an item can't be read
   */
  public static List<LOBA_PR_Necessidades.Requisito> novas(
    String earlier,
    String added,
    Integer after
  ) {
    List<String> numbered = new List<String>();
    for (String text : new List<String>{ earlier, added }) {
      for (String raw : (text ?? '').split('\n')) {
        String item = raw.trim()
          .replaceFirst('^(?:[-•]\\s*)?(?:\\d{1,3}\\s*[.)]\\s*)?', '');
        if (
          item.length() == 0 ||
          item.toUpperCase().startsWith(LOBA_PR_Necessidades.DEADLINE_PREFIX)
        ) {
          continue;
        }
        numbered.add((after + numbered.size() + 1) + '. ' + complete(item));
      }
    }
    return numbered.isEmpty()
      ? new List<LOBA_PR_Necessidades.Requisito>()
      : LOBA_PR_Necessidades.parse(String.join(numbered, '\n'));
  }

  /**
   * The items added, unnumbered, for the next call and for the save.
   * @param added The new requirements
   * @return «função · quantidade · fonte» per line, or blank
   */
  public static String texto(List<LOBA_PR_Necessidades.Requisito> added) {
    List<String> lines = new List<String>();
    for (LOBA_PR_Necessidades.Requisito need : added) {
      lines.add(
        need.funcao +
          LOBA_PR_Necessidades.SEP +
          (need.quantidade == null
            ? UNKNOWN_QUANTITY
            : String.valueOf(need.quantidade)) +
          LOBA_PR_Necessidades.SEP +
          need.fonte
      );
    }
    return String.join(lines, '\n');
  }

  /**
   * The deal's saved needs (none when blank).
   * @param deal The deal
   * @return Requirements in order
   * @throws LOBA_PR_Necessidades.FormatoException When the saved text can't be read
   */
  public static List<LOBA_PR_Necessidades.Requisito> gravadas(
    Opportunity deal
  ) {
    return String.isBlank(deal.LOBA_Necessidades_Validadas__c)
      ? new List<LOBA_PR_Necessidades.Requisito>()
      : LOBA_PR_Necessidades.parse(deal.LOBA_Necessidades_Validadas__c);
  }

  /**
   * The saved needs with the added ones after them, in the stored format, the deadline kept.
   * @param deal The deal
   * @param added The new requirements, numbered after the saved ones
   * @return Text for LOBA_Necessidades_Validadas__c
   */
  public static String juntas(
    Opportunity deal,
    List<LOBA_PR_Necessidades.Requisito> added
  ) {
    List<LOBA_PR_Necessidades.Requisito> all = gravadas(deal);
    all.addAll(added);
    return LOBA_PR_Necessidades.format(
      all,
      LOBA_PR_Necessidades.prazo(deal.LOBA_Necessidades_Validadas__c)
    );
  }

  /** Fills the start's lines with the deal's current ones (no gift, installation or transport); returns the missing. */
  private static List<String> keep(
    Inicio start,
    Opportunity deal,
    List<PricebookEntry> catalogue
  ) {
    Map<Id, PricebookEntry> byId = new Map<Id, PricebookEntry>(catalogue);
    List<OpportunityLineItem> items = new List<OpportunityLineItem>();
    List<String> missing = new List<String>();
    for (OpportunityLineItem item : deal.OpportunityLineItems) {
      if (
        item.Description == GIFT ||
        WORKED_OUT.contains(item.Product2.ProductCode)
      ) {
        continue;
      }
      if (byId.containsKey(item.PricebookEntryId)) {
        items.add(item);
      } else {
        missing.add(item.Product2.Name);
      }
    }
    start.linhas = LOBA_PR_Quantidades.fromItems(items, catalogue);
    return missing;
  }

  /** «abatedor» → «abatedor · ? · comercial»; «abatedor · 2» → «abatedor · 2 · comercial». */
  private static String complete(String item) {
    Integer parts = item.split('·').size();
    if (parts == 1) {
      return item +
        LOBA_PR_Necessidades.SEP +
        UNKNOWN_QUANTITY +
        LOBA_PR_Necessidades.SEP +
        REP;
    }
    return parts == 2 ? item + LOBA_PR_Necessidades.SEP + REP : item;
  }
}
