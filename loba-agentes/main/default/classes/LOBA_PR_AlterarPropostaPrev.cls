/**
 * What the review of LOBA_PR_AlterarProposta says: one line per change, the lines as they will be, the total, and the
 * closing ask; and the rehearsal that gives the real numbers when the org allows it.
 *
 * The rehearsal (LOBA_PR_Ensaio, switched on by LOBA_AC_Config.REHEARSAL) only ever updates records that exist, one object
 * at a time: either the proposal's own fields (the conditions, the org's discount field) or the lines' quantity and
 * discount, never both, and never with a line added or removed (a rolled-back insert still uses up numbers). It reads the
 * total and the org's own fields (needs approval, what is missing, the extra Quote fields) as the org calculates them.
 * Without a rehearsal the total is an estimate at the lines' prices, and the text says so. Nothing here writes a record
 * and no client's field is named: the fields come from LOBA_AC_Config.
 */
public with sharing class LOBA_PR_AlterarPropostaPrev {
  private static final Set<String> NO_WORDS = new Set<String>{
    'nao',
    'no',
    'false',
    'n',
    '0',
    'nenhum',
    'nenhuma'
  };

  /** What a rehearsal showed. */
  public class Ensaio {
    /** True when the org's own numbers were read. */
    public Boolean feito = false;
    /** The org's refusal, in its own words; null when it did not refuse. */
    public String erro;
    /** The proposal's total as the org calculates it. */
    public Decimal total;
    /** The org's «needs approval» field, when it keeps one. */
    public Boolean precisaAprovacao = false;
    /** The org's «what is missing» text, when it keeps one and it is not blank. */
    public String falta;
    /** «Label: value» for each extra Quote field the org lists. */
    public List<String> extras = new List<String>();
  }

  private LOBA_PR_AlterarPropostaPrev() {
    // Static methods only.
  }

  // ─── Rehearsal ───────────────────────────────────────────────────────

  /**
   * Whether the change can be rehearsed: the rehearsal is on, nothing is added or removed, and the change touches either
   * the proposal's fields or its lines, not both.
   * @param change The closed change
   * @return True when ensaiar will give the org's numbers
   */
  public static Boolean ensaiavel(
    LOBA_PR_AlterarPropostaLeitura.Mudanca change
  ) {
    return LOBA_PR_Ensaio.isOn() &&
      change.novas.isEmpty() &&
      change.sai.isEmpty() &&
      onLines(change) != onQuote(change);
  }

  private static Boolean onLines(
    LOBA_PR_AlterarPropostaLeitura.Mudanca change
  ) {
    return !change.quantidade.isEmpty() || !change.desconto.isEmpty();
  }

  private static Boolean onQuote(
    LOBA_PR_AlterarPropostaLeitura.Mudanca change
  ) {
    return !change.condicoes.values.isEmpty() ||
      (change.campoDesconto != null &&
      change.descontoGeral != null);
  }

  /**
   * Rehearses the updates and reads what the org gives. Nothing is saved.
   * @param change A closed change for which ensaiavel is true
   * @return The org's numbers, or its refusal in erro; feito is false when the numbers could not be read back
   */
  public static Ensaio ensaiar(LOBA_PR_AlterarPropostaLeitura.Mudanca change) {
    Ensaio shown = new Ensaio();
    Boolean lines = onLines(change);
    String prefix = lines ? 'Quote.' : '';
    List<SObject> updates = lines
      ? lineUpdates(change)
      : new List<SObject>{ quoteUpdate(change) };
    String needs = readable(LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD);
    String missing = readable(LOBA_AC_Config.QUOTE_MISSING_FIELD);
    List<LOBA_AC_CamposExtra.Extra> extras = LOBA_PR_PropostaLeitura.extras();
    List<String> fields = new List<String>{ prefix + 'TotalPrice' };
    for (String field : new List<String>{ needs, missing }) {
      if (field != null) {
        fields.add(prefix + field);
      }
    }
    for (String path : LOBA_AC_CamposExtra.selectFields(extras)) {
      fields.add(prefix + path);
    }
    LOBA_PR_Ensaio.Resultado result = LOBA_PR_Ensaio.run(updates, fields);
    if (result.refused) {
      shown.erro = result.message;
      return shown;
    }
    Map<String, Object> values = result.values.get(updates[0].Id);
    if (values == null) {
      return shown;
    }
    shown.feito = true;
    shown.total = (Decimal) values.get(prefix + 'TotalPrice');
    shown.precisaAprovacao = needs != null && isYes(values.get(prefix + needs));
    if (missing != null && values.get(prefix + missing) != null) {
      String text = String.valueOf(values.get(prefix + missing)).trim();
      shown.falta = text == '' ? null : text;
    }
    for (LOBA_AC_CamposExtra.Extra extra : extras) {
      Object value = values.get(prefix + extra.path());
      String text = extra.relationship == null
        ? LOBA_AC_CamposExtra.format(extra.field, value)
        : (value == null ? null : String.valueOf(value));
      if (String.isNotBlank(text)) {
        shown.extras.add(extra.field.getLabel() + ': ' + text);
      }
    }
    return shown;
  }

  private static List<SObject> lineUpdates(
    LOBA_PR_AlterarPropostaLeitura.Mudanca change
  ) {
    Set<Id> ids = new Set<Id>(change.quantidade.keySet());
    ids.addAll(change.desconto.keySet());
    List<SObject> updates = new List<SObject>();
    for (QuoteLineItem line : change.atuais) {
      if (!ids.contains(line.Id)) {
        continue;
      }
      QuoteLineItem patch = new QuoteLineItem(Id = line.Id);
      if (change.quantidade.containsKey(line.Id)) {
        patch.Quantity = change.quantidade.get(line.Id);
      }
      if (change.desconto.containsKey(line.Id)) {
        patch.Discount = change.desconto.get(line.Id);
      }
      updates.add(patch);
    }
    return updates;
  }

  private static Quote quoteUpdate(
    LOBA_PR_AlterarPropostaLeitura.Mudanca change
  ) {
    Quote patch = new Quote(Id = change.proposta.Id);
    LOBA_PR_CamposEscrita.apply(patch, change.condicoes.values);
    if (change.campoDesconto != null && change.descontoGeral != null) {
      LOBA_PR_CamposEscrita.apply(
        patch,
        new Map<String, Object>{ change.campoDesconto => change.descontoGeral }
      );
    }
    return patch;
  }

  /** The Quote field a setting names, as the schema spells it, when it exists and the user can read it. */
  private static String readable(String configKey) {
    String name = (LOBA_AC_Config.get(configKey) ?? '').trim();
    Schema.SObjectField token = name == ''
      ? null
      : Schema.SObjectType.Quote.fields.getMap().get(name);
    return token != null && token.getDescribe().isAccessible()
      ? token.getDescribe().getName()
      : null;
  }

  /** True for a checked box, a non-zero number or a text that is not blank or a «no». */
  private static Boolean isYes(Object value) {
    if (value == null) {
      return false;
    }
    if (value instanceof Boolean) {
      return (Boolean) value;
    }
    if (value instanceof Decimal) {
      return (Decimal) value != 0;
    }
    String text = LOBA_AC_Pesquisa.plain(String.valueOf(value));
    return text != '' && !NO_WORDS.contains(text);
  }

  // ─── The text ────────────────────────────────────────────────────────

  /**
   * One line per change, in this order: the lines that leave or change, the lines that enter, the conditions and the
   * proposal discount.
   * @param change The closed change
   * @return The lines; empty when nothing changes
   */
  public static List<String> mudancas(
    LOBA_PR_AlterarPropostaLeitura.Mudanca change
  ) {
    List<String> text = new List<String>();
    for (QuoteLineItem line : change.atuais) {
      String name = line.Product2.Name;
      if (change.sai.contains(line.Id)) {
        text.add(
          String.format(
            System.Label.LOBA_PR_AlterarProposta_Sai,
            new List<String>{ name }
          )
        );
        continue;
      }
      if (change.quantidade.containsKey(line.Id)) {
        text.add(
          String.format(
            System.Label.LOBA_PR_AlterarProposta_Muda,
            new List<String>{
              name,
              LOBA_PR_LinhasPedido.qty(line.Quantity),
              LOBA_PR_LinhasPedido.qty(change.quantidade.get(line.Id))
            }
          )
        );
      }
      if (change.desconto.containsKey(line.Id)) {
        text.add(
          String.format(
            System.Label.LOBA_PR_AlterarProposta_MudaDescontoLinha,
            new List<String>{
              name,
              percent(line.Discount),
              percent(change.desconto.get(line.Id))
            }
          )
        );
      }
    }
    for (LOBA_PR_LinhasPedido.Linha line : change.novas) {
      text.add(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_Entra,
          new List<String>{ lineText(line) }
        )
      );
    }
    addConditions(change, text);
    if (change.campoDesconto != null && change.descontoGeral != null) {
      text.add(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_MudaDescontoCampo,
          new List<String>{
            percent(
              LOBA_PR_AlterarPropostaLeitura.current(
                change.proposta,
                change.campoDesconto
              )
            ),
            percent(change.descontoGeral)
          }
        )
      );
    }
    return text;
  }

  private static void addConditions(
    LOBA_PR_AlterarPropostaLeitura.Mudanca change,
    List<String> text
  ) {
    Map<String, Schema.SObjectField> fields = Schema.SObjectType.Quote.fields.getMap();
    for (String name : change.condicoes.order) {
      Schema.DescribeFieldResult field = fields.get(name).getDescribe();
      text.add(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_Muda,
          new List<String>{
            field.getLabel(),
            LOBA_AC_CamposExtra.format(field, change.proposta.get(name)) ??
              System.Label.LOBA_PR_AlterarProposta_SemValor,
            LOBA_AC_CamposExtra.format(
              field,
              change.condicoes.values.get(name)
            ) ?? System.Label.LOBA_PR_AlterarProposta_SemValor
          }
        )
      );
    }
  }

  /**
   * The whole review text: the proposal and its deal, what changes, the lines as they will be, the total (the org's when
   * a rehearsal ran, otherwise an estimate), what the org said in the rehearsal, a warning when needed, and the ask.
   * @param change The closed change
   * @param rehearsal What the rehearsal showed; null when none ran
   * @param rule The sentence that says which proposal was chosen when the deal has several; may be blank
   * @return The text, one sentence or line per row
   */
  public static String texto(
    LOBA_PR_AlterarPropostaLeitura.Mudanca change,
    Ensaio rehearsal,
    String rule
  ) {
    Quote quote = change.proposta;
    List<String> text = new List<String>{
      String.format(
        System.Label.LOBA_PR_AlterarProposta_PrevProposta,
        new List<String>{
          quote.QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(Schema.Quote.Status, quote.Status),
          quote.Opportunity?.Name ?? '',
          quote.Opportunity?.Account?.Name ?? ''
        }
      )
    };
    if (String.isNotBlank(rule)) {
      text.add(rule);
    }
    if (quote.OwnerId != UserInfo.getUserId()) {
      // The owner's name may be hidden from the user (private user sharing): then it is only «somebody else».
      text.add(
        quote.Owner?.Name == null
          ? System.Label.LOBA_PR_AlterarProposta_PrevDeOutroSemNome
          : String.format(
              System.Label.LOBA_PR_AlterarProposta_PrevDeOutro,
              new List<String>{ quote.Owner.Name }
            )
      );
    }
    text.addAll(mudancas(change));
    text.add(System.Label.LOBA_PR_AlterarProposta_PrevFicaCom);
    Decimal estimate = 0;
    Boolean ownDiscount = false;
    for (
      LOBA_PR_AlterarPropostaLeitura.LinhaFinal line : LOBA_PR_AlterarPropostaLeitura.finais(
        change
      )
    ) {
      text.add(lineText(line));
      estimate += line.total();
      ownDiscount = ownDiscount || (line.desconto ?? 0) != 0;
    }
    Boolean real =
      rehearsal != null &&
      rehearsal.feito &&
      rehearsal.total != null;
    text.add(
      String.format(
        real
          ? System.Label.LOBA_PR_AlterarProposta_PrevTotalReal
          : System.Label.LOBA_PR_AlterarProposta_PrevTotalEstimado,
        new List<String>{
          LOBA_PR_LinhasPedido.money(real ? rehearsal.total : estimate)
        }
      )
    );
    if (rehearsal != null && rehearsal.feito) {
      addOrgSays(text, quote.QuoteNumber, rehearsal);
    }
    if (
      ownDiscount &&
      change.campoDesconto != null &&
      change.descontoGeral != null
    ) {
      text.add(System.Label.LOBA_PR_AlterarProposta_PrevAvisoDescontos);
    }
    text.add(
      String.format(
        System.Label.LOBA_PR_AlterarProposta_PrevOk,
        new List<String>{ quote.QuoteNumber }
      )
    );
    return String.join(text, '\n');
  }

  private static void addOrgSays(
    List<String> text,
    String quoteNumber,
    Ensaio rehearsal
  ) {
    if (rehearsal.precisaAprovacao) {
      text.add(
        String.format(
          System.Label.LOBA_PR_Resultado_PrecisaAprovacao,
          new List<String>{ quoteNumber }
        )
      );
    }
    if (rehearsal.falta != null) {
      text.add(
        String.format(
          System.Label.LOBA_PR_Resultado_Falta,
          new List<String>{ quoteNumber, rehearsal.falta }
        )
      );
    }
    text.addAll(rehearsal.extras);
  }

  private static String lineText(
    LOBA_PR_AlterarPropostaLeitura.LinhaFinal line
  ) {
    List<String> parts = new List<String>{
      LOBA_PR_LinhasPedido.qty(line.quantidade) +
      ' × ' +
      line.nome,
      LOBA_PR_LinhasPedido.money(line.preco),
      LOBA_PR_LinhasPedido.money(line.total())
    };
    if ((line.desconto ?? 0) != 0) {
      parts.add(
        String.format(
          System.Label.LOBA_PR_LinhasPedido_Desconto,
          new List<String>{ LOBA_PR_LinhasPedido.qty(line.desconto) }
        )
      );
    }
    return String.join(parts, ' · ');
  }

  /** The text of a new line, as the create action's preview writes it (without the stock). */
  private static String lineText(LOBA_PR_LinhasPedido.Linha line) {
    LOBA_PR_AlterarPropostaLeitura.LinhaFinal one = new LOBA_PR_AlterarPropostaLeitura.LinhaFinal();
    one.nome = line.entrada.Product2.Name;
    one.preco = line.entrada.UnitPrice;
    one.quantidade = line.quantidade;
    one.desconto = line.desconto;
    return lineText(one);
  }

  private static String percent(Decimal value) {
    return (value ?? 0) == 0
      ? System.Label.LOBA_PR_AlterarProposta_SemDesconto
      : LOBA_PR_LinhasPedido.qty(value) + ' %';
  }
}
