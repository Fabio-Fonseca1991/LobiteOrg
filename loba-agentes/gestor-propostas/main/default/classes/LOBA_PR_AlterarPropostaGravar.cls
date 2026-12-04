/**
 * The write side of LOBA_PR_AlterarProposta: what the token carries (payload) and how the save puts it in the org
 * (aplicar). The save reads only the token: the lines to delete and to update are named by their Ids, the new lines and
 * the conditions come back through LOBA_PR_LinhasPedido.fromPayload and LOBA_PR_CamposEscrita.fromPayload, and every one is
 * checked again against the proposal as it is now (a line that is not the proposal's any more, a product that left the
 * price book, a field that is gone). Then, as the user and inside a savepoint: delete, update, insert, and the proposal's
 * own fields. Any failure rolls everything back and answers with the org's own message (LOBA_PR_Erros).
 */
public with sharing class LOBA_PR_AlterarPropostaGravar {
  /** Token payload: the Ids of the lines to delete, as text. */
  public static final String KEY_DELETE = 'x';
  /** Token payload: the lines to update, each a map with the Id (i) and, when they change, the quantity (q) and the discount (d). */
  public static final String KEY_UPDATE = 'u';
  /** Token payload: the new lines (LOBA_PR_LinhasPedido.toPayload). */
  public static final String KEY_LINES = 'l';
  /** Token payload: the field values of the conditions (LOBA_PR_CamposEscrita.toPayload). */
  public static final String KEY_FIELDS = 'f';
  /** Token payload: the proposal discount in percent, as text; absent when none was asked. */
  public static final String KEY_DISCOUNT = 'd';
  /** Token payload: the API name of the proposal-level discount field in use; absent when the lines carry it. */
  public static final String KEY_DISCOUNT_FIELD = 'df';

  /** What the save did. */
  public class Aplicada {
    /** The org's or the product's sentence when nothing was saved; null when the proposal was changed. */
    public String erro;
    /** The deal's picture taken just before the write, for the read-back; null when nothing was written. */
    public LOBA_PR_Resultado.Foto antes;
  }

  private LOBA_PR_AlterarPropostaGravar() {
    // Static methods only.
  }

  /**
   * The payload of a change, for the token. Everything survives JSON: text, numbers, booleans, lists and maps.
   * @param change The closed change
   * @return The payload
   */
  public static Map<String, Object> payload(
    LOBA_PR_AlterarPropostaLeitura.Mudanca change
  ) {
    List<Object> deletes = new List<Object>();
    List<Object> updates = new List<Object>();
    for (QuoteLineItem line : change.atuais) {
      if (change.sai.contains(line.Id)) {
        deletes.add(String.valueOf(line.Id));
      } else if (
        change.quantidade.containsKey(line.Id) ||
        change.desconto.containsKey(line.Id)
      ) {
        Map<String, Object> row = new Map<String, Object>{
          'i' => String.valueOf(line.Id)
        };
        if (change.quantidade.containsKey(line.Id)) {
          row.put('q', String.valueOf(change.quantidade.get(line.Id)));
        }
        if (change.desconto.containsKey(line.Id)) {
          row.put('d', change.desconto.get(line.Id)?.toPlainString());
        }
        updates.add(row);
      }
    }
    return new Map<String, Object>{
      KEY_DELETE => deletes,
      KEY_UPDATE => updates,
      KEY_LINES => LOBA_PR_LinhasPedido.toPayload(change.novas),
      KEY_FIELDS => LOBA_PR_CamposEscrita.toPayload(change.condicoes.values),
      KEY_DISCOUNT => change.descontoGeral?.toPlainString(),
      KEY_DISCOUNT_FIELD => change.campoDesconto
    };
  }

  /**
   * Writes what the token carries on the proposal, as the user.
   * @param quote The proposal as it is now, read by LOBA_PR_AlterarPropostaLeitura.quote
   * @param carga The token's payload
   * @return The sentence that says why nothing was saved, or null with the picture taken before the write
   */
  public static Aplicada aplicar(Quote quote, Map<String, Object> carga) {
    Aplicada done = new Aplicada();
    List<QuoteLineItem> current = LOBA_PR_AlterarPropostaLeitura.linhas(
      quote.Id
    );
    List<QuoteLineItem> deletes = new List<QuoteLineItem>();
    List<QuoteLineItem> updates = new List<QuoteLineItem>();
    done.erro = readLines(current, carga, deletes, updates);
    if (done.erro != null) {
      return done;
    }
    LOBA_PR_LinhasPedido.Leitura added = LOBA_PR_LinhasPedido.fromPayload(
      (List<Object>) carga.get(KEY_LINES),
      quote.Pricebook2Id
    );
    if (added.erro != null) {
      done.erro = added.erro;
      return done;
    }
    if (current.size() - deletes.size() + added.linhas.size() < 1) {
      done.erro = String.format(
        System.Label.LOBA_PR_AlterarProposta_TirarTudo,
        new List<String>{ quote.QuoteNumber }
      );
      return done;
    }
    Quote own = new Quote(Id = quote.Id);
    done.erro = readFields(own, carga);
    if (done.erro != null) {
      return done;
    }
    done.antes = LOBA_PR_Resultado.fotografar(quote.OpportunityId);
    Savepoint point = Database.setSavepoint();
    try {
      if (!deletes.isEmpty()) {
        delete as user deletes;
      }
      if (!updates.isEmpty()) {
        update as user updates;
      }
      if (!added.linhas.isEmpty()) {
        insert as user LOBA_PR_LinhasPedido.toQuoteLines(
          added.linhas,
          quote.Id
        );
      }
      if (hasFields(own)) {
        update as user own;
      }
    } catch (Exception e) {
      Database.rollback(point);
      done.erro = LOBA_PR_Erros.fromException(e);
      done.antes = null;
    }
    return done;
  }

  /** The lines to delete and to update, each checked to be one of the proposal's lines now. */
  private static String readLines(
    List<QuoteLineItem> current,
    Map<String, Object> carga,
    List<QuoteLineItem> deletes,
    List<QuoteLineItem> updates
  ) {
    Map<Id, QuoteLineItem> byId = new Map<Id, QuoteLineItem>(current);
    try {
      for (Object raw : listOf(carga.get(KEY_DELETE))) {
        QuoteLineItem line = byId.get(Id.valueOf(String.valueOf(raw)));
        if (line == null) {
          return LOBA_PR_Pedido.ERROR_CHANGED;
        }
        deletes.add(line);
      }
      for (Object raw : listOf(carga.get(KEY_UPDATE))) {
        Map<String, Object> row = (Map<String, Object>) raw;
        Id lineId = Id.valueOf(String.valueOf(row.get('i')));
        if (!byId.containsKey(lineId)) {
          return LOBA_PR_Pedido.ERROR_CHANGED;
        }
        QuoteLineItem patch = new QuoteLineItem(Id = lineId);
        if (row.containsKey('q')) {
          patch.Quantity = Decimal.valueOf(String.valueOf(row.get('q')));
        }
        if (row.containsKey('d')) {
          patch.Discount = row.get('d') == null
            ? null
            : Decimal.valueOf(String.valueOf(row.get('d')));
        }
        updates.add(patch);
      }
    } catch (Exception e) {
      return LOBA_PR_Pedido.ERROR_BROKEN;
    }
    return null;
  }

  /** The proposal's own fields from the token: the conditions, and the discount in the org's field when it names one. */
  private static String readFields(Quote own, Map<String, Object> carga) {
    LOBA_PR_CamposEscrita.Result fields = LOBA_PR_CamposEscrita.fromPayload(
      'Quote',
      (Map<String, Object>) carga.get(KEY_FIELDS)
    );
    if (!fields.ok()) {
      return fields.errorText();
    }
    LOBA_PR_CamposEscrita.apply(own, fields.values);
    String discount = (String) carga.get(KEY_DISCOUNT);
    String field = (String) carga.get(KEY_DISCOUNT_FIELD);
    if (discount != null && field != null) {
      if (LOBA_PR_AlterarPropostaLeitura.campoAtualizavel(field) == null) {
        return String.format(
          System.Label.LOBA_PR_CriarProposta_CampoDescontoInvalido,
          new List<String>{ field }
        );
      }
      LOBA_PR_CamposEscrita.apply(
        own,
        new Map<String, Object>{ field => Decimal.valueOf(discount) }
      );
    }
    return null;
  }

  /** Whether a field other than the Id was set on the record. */
  private static Boolean hasFields(Quote own) {
    return own.getPopulatedFieldsAsMap().size() > 1;
  }

  private static List<Object> listOf(Object raw) {
    return raw == null ? new List<Object>() : (List<Object>) raw;
  }
}
