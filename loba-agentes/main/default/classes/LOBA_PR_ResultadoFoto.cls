/**
 * The reader behind LOBA_PR_Resultado.fotografar: takes the picture of a deal and of what hangs from it (its proposals,
 * its lines, the assets on the lines, its orders), in user mode, with a handful of queries (the deal, the proposals, the
 * lines, and the orders when the org links them to deals: four at most). Each read is separate and tolerant: what the user
 * cannot read, or what a setting names and the org does not have, is remembered as not read and never throws.
 *
 * The org's own words arrive through LOBA_AC_Config: the optional Quote fields QUOTE_NEEDS_APPROVAL_FIELD and
 * QUOTE_MISSING_FIELD, the lookup from the deal's line to an Asset LINE_ASSET_FIELD and the Asset's state field
 * ASSET_STATE_FIELD. A setting that does not exist, is not readable or is not what it should be (a lookup to Asset) is
 * ignored, as the readers of LOBA_AC_CamposExtra ignore a missing extra field.
 */
public with sharing class LOBA_PR_ResultadoFoto {
  /** What a proposal read carries before the optional fields. */
  private static final List<String> QUOTE_FIELDS = new List<String>{
    'Id',
    'QuoteNumber',
    'Name',
    'Status',
    'TotalPrice',
    'ExpirationDate',
    'LineItemCount',
    'SystemModstamp'
  };
  /** Words of a text field that mean «no» when it stands for the approval flag. */
  private static final Set<String> NO_WORDS = new Set<String>{
    'nao',
    'no',
    'false',
    'n',
    '0'
  };

  private LOBA_PR_ResultadoFoto() {
    // Static methods only.
  }

  /**
   * Takes the picture of a deal and of what hangs from it.
   * @param dealId The deal; null gives a picture where nothing could be read
   * @return The picture; the *Visivel flags say which parts were read
   */
  public static LOBA_PR_Resultado.Foto take(Id dealId) {
    LOBA_PR_Resultado.Foto foto = new LOBA_PR_Resultado.Foto();
    foto.negocioId = dealId;
    if (dealId == null) {
      return foto;
    }
    readDeal(foto);
    readQuotes(foto);
    readLines(foto);
    readOrders(foto);
    return foto;
  }

  /**
   * The label of an order status, for a sentence.
   * @param value The Order.Status API value
   * @return The label; the value itself when the org has no such picklist
   */
  public static String orderStateLabel(String value) {
    Schema.SObjectField status = orderFields()?.get('status');
    return status == null
      ? value
      : LOBA_AC_PicklistLabels.labelOf(status, value);
  }

  // ─── The deal ────────────────────────────────────────────────────────

  private static void readDeal(LOBA_PR_Resultado.Foto foto) {
    Id dealId = foto.negocioId;
    try {
      List<Opportunity> rows = (List<Opportunity>) Database.queryWithBinds(
        'SELECT ' +
          String.join(
            LOBA_AC_CampoValor.selectFields(
              new List<String>{
                'Id',
                'StageName',
                'IsClosed',
                'CloseDate',
                'SystemModstamp'
              }
            ),
            ', '
          ) +
          ' FROM Opportunity WHERE Id = :dealId LIMIT 1',
        new Map<String, Object>{ 'dealId' => dealId },
        AccessLevel.USER_MODE
      );
      if (rows.isEmpty()) {
        return;
      }
      foto.negocioVisivel = true;
      foto.etapa = rows[0].StageName;
      foto.valor = LOBA_AC_Config.value(rows[0]);
      foto.fecho = rows[0].CloseDate;
      foto.fechado = rows[0].IsClosed;
      foto.negocioCarimbo = rows[0].SystemModstamp;
    } catch (Exception e) {
      // The user cannot read deals (or this one): the picture says so and the report says it too.
      foto.negocioVisivel = false;
    }
  }

  // ─── The proposals ───────────────────────────────────────────────────

  private static void readQuotes(LOBA_PR_Resultado.Foto foto) {
    Id dealId = foto.negocioId;
    String needs = usableQuoteField(LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD);
    String missing = usableQuoteField(LOBA_AC_Config.QUOTE_MISSING_FIELD);
    List<String> fields = new List<String>(QUOTE_FIELDS);
    for (String optional : new List<String>{ needs, missing }) {
      if (optional != null && !new Set<String>(fields).contains(optional)) {
        fields.add(optional);
      }
    }
    try {
      for (
        SObject row : Database.queryWithBinds(
          'SELECT ' +
            String.join(fields, ', ') +
            ' FROM Quote WHERE OpportunityId = :dealId ORDER BY CreatedDate, QuoteNumber',
          new Map<String, Object>{ 'dealId' => dealId },
          AccessLevel.USER_MODE
        )
      ) {
        foto.propostas.add(toProposal(row, needs, missing));
      }
      foto.propostasVisiveis = true;
    } catch (Exception e) {
      // No access to proposals: not visible, nothing half-read.
      foto.propostasVisiveis = false;
      foto.propostas = new List<LOBA_PR_Resultado.PropostaFoto>();
    }
  }

  private static LOBA_PR_Resultado.PropostaFoto toProposal(
    SObject row,
    String needsField,
    String missingField
  ) {
    LOBA_PR_Resultado.PropostaFoto proposal = new LOBA_PR_Resultado.PropostaFoto();
    proposal.id = row.Id;
    proposal.numero = (String) row.get('QuoteNumber');
    proposal.nome = (String) row.get('Name');
    proposal.estado = (String) row.get('Status');
    proposal.total = (Decimal) row.get('TotalPrice');
    proposal.validade = (Date) row.get('ExpirationDate');
    proposal.linhas = (Integer) row.get('LineItemCount');
    proposal.carimbo = (Datetime) row.get('SystemModstamp');
    if (needsField != null) {
      proposal.precisaAprovacao = isYes(row.get(needsField));
    }
    if (missingField != null) {
      proposal.falta = missingText(row.get(missingField));
    }
    return proposal;
  }

  /**
   * The org's «what is missing» text, or null when it says nothing: blank, or a placeholder without a letter or a
   * digit (a formula that answers «—» once the proposal left its first statuses).
   */
  public static String missingText(Object value) {
    String text = value == null ? '' : String.valueOf(value).trim();
    return Pattern.matches('[^\\p{L}\\p{N}]*', text) ? null : text;
  }

  /** True for a checked box, a non-zero number or a text that is not blank or a «no». */
  @TestVisible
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

  /** The API name (as the schema spells it) of a Quote field a setting names, when it exists and the user can read it. */
  private static String usableQuoteField(String configKey) {
    String name = (LOBA_AC_Config.get(configKey) ?? '').trim();
    if (name == '') {
      return null;
    }
    Schema.SObjectField token = Schema.SObjectType.Quote.fields.getMap()
      .get(name);
    return token != null && token.getDescribe().isAccessible()
      ? token.getDescribe().getName()
      : null;
  }

  // ─── The lines and their assets ──────────────────────────────────────

  private static void readLines(LOBA_PR_Resultado.Foto foto) {
    Id dealId = foto.negocioId;
    Schema.DescribeFieldResult assetLookup = usableLookup(
      LOBA_AC_Config.get(LOBA_AC_Config.LINE_ASSET_FIELD),
      Schema.Asset.SObjectType
    );
    String stateField = assetLookup == null
      ? null
      : usableState(
          LOBA_AC_Config.get(LOBA_AC_Config.ASSET_STATE_FIELD),
          Schema.SObjectType.Asset
        );
    String relationship = assetLookup?.getRelationshipName();
    try {
      applyLines(
        foto,
        Database.queryWithBinds(
          lineQuery(assetLookup?.getName(), relationship, stateField),
          new Map<String, Object>{ 'dealId' => dealId },
          AccessLevel.USER_MODE
        ),
        assetLookup?.getName(),
        relationship,
        stateField
      );
    } catch (Exception e) {
      // No access to the deal's lines: not visible.
      foto.linhasVisiveis = false;
      foto.linhasNumero = 0;
      foto.quantidades = new Map<Id, Decimal>();
      foto.ativosLidos = false;
      foto.ativos = new List<LOBA_PR_Resultado.AtivoLinha>();
    }
  }

  /** Puts the lines read on the picture: their number, the quantity by product and, with an asset lookup, the assets. */
  @TestVisible
  private static void applyLines(
    LOBA_PR_Resultado.Foto foto,
    List<SObject> lines,
    String idField,
    String relationship,
    String stateField
  ) {
    foto.linhasNumero = lines.size();
    for (SObject line : lines) {
      Id product = (Id) line.get('Product2Id');
      foto.quantidades.put(
        product,
        (foto.quantidades.get(product) ?? 0) + (Decimal) line.get('Quantity')
      );
    }
    foto.linhasVisiveis = true;
    if (idField != null) {
      foto.ativosLidos = true;
      foto.estadoCampo = stateField;
      foto.ativos = assetsOf(lines, idField, relationship, stateField);
    }
  }

  /**
   * The query of a deal's lines, with the lookup to an asset (and its name and state) when the org has one. Every name
   * comes from the schema (usableLookup), never from user text; the deal is a bind.
   */
  @TestVisible
  private static String lineQuery(
    String idField,
    String relationship,
    String stateField
  ) {
    List<String> fields = new List<String>{ 'Id', 'Quantity', 'Product2Id' };
    if (idField != null) {
      if (idField.toLowerCase() != 'product2id') {
        fields.add(idField);
      }
      fields.add(relationship + '.Name');
      if (stateField != null) {
        fields.add(relationship + '.' + stateField);
      }
    }
    return 'SELECT ' +
      String.join(fields, ', ') +
      ' FROM OpportunityLineItem WHERE OpportunityId = :dealId ORDER BY CreatedDate, Id';
  }

  /** The asset of each line (a line without one is kept, with no asset), with the asset's name and state. */
  @TestVisible
  private static List<LOBA_PR_Resultado.AtivoLinha> assetsOf(
    List<SObject> lines,
    String idField,
    String relationship,
    String stateField
  ) {
    List<LOBA_PR_Resultado.AtivoLinha> assets = new List<LOBA_PR_Resultado.AtivoLinha>();
    for (SObject line : lines) {
      LOBA_PR_Resultado.AtivoLinha row = new LOBA_PR_Resultado.AtivoLinha();
      row.linhaId = line.Id;
      row.ativoId = (Id) line.get(idField);
      SObject asset = row.ativoId == null ||
        relationship == null
        ? null
        : line.getSObject(relationship);
      row.ativoNome = (String) asset?.get('Name');
      if (stateField != null && asset != null) {
        Object state = asset.get(stateField);
        row.estado = state == null ? null : String.valueOf(state);
      }
      assets.add(row);
    }
    return assets;
  }

  /**
   * The lookup from the deal's line to the target object (an Asset) a setting names, when the field exists, is readable
   * and points at the target.
   * @param name The field's API name as configured
   * @param target The object the lookup must point at
   * @return The field's describe; null when the setting is blank, wrong or unreadable
   */
  @TestVisible
  private static Schema.DescribeFieldResult usableLookup(
    String name,
    Schema.SObjectType target
  ) {
    Schema.SObjectField token = String.isBlank(name)
      ? null
      : Schema.SObjectType.OpportunityLineItem.fields.getMap().get(name.trim());
    if (token == null) {
      return null;
    }
    Schema.DescribeFieldResult field = token.getDescribe();
    return field.isAccessible() &&
      field.getType() == Schema.DisplayType.REFERENCE &&
      field.getReferenceTo().contains(target) &&
      field.getRelationshipName() != null
      ? field
      : null;
  }

  /** The state field a setting names on the asset's object, as the schema spells it, when it exists and is readable. */
  @TestVisible
  private static String usableState(
    String name,
    Schema.DescribeSObjectResult owner
  ) {
    Schema.SObjectField token = String.isBlank(name)
      ? null
      : owner.fields.getMap().get(name.trim());
    return token != null && token.getDescribe().isAccessible()
      ? token.getDescribe().getName()
      : null;
  }

  // ─── The orders ──────────────────────────────────────────────────────

  private static void readOrders(LOBA_PR_Resultado.Foto foto) {
    Map<String, Schema.SObjectField> fields = orderFields();
    if (fields == null || !fields.containsKey('opportunityid')) {
      return;
    }
    Id dealId = foto.negocioId;
    try {
      foto.encomendas = ordersOf(
        Database.queryWithBinds(
          'SELECT Id, OrderNumber, Status FROM Order WHERE OpportunityId = :dealId ORDER BY CreatedDate, OrderNumber',
          new Map<String, Object>{ 'dealId' => dealId },
          AccessLevel.USER_MODE
        )
      );
      foto.encomendasVisiveis = true;
    } catch (Exception e) {
      // The user cannot read orders: skipped, with no sentence (an org without orders is the usual case).
      foto.encomendasVisiveis = false;
    }
  }

  @TestVisible
  private static List<LOBA_PR_Resultado.EncomendaFoto> ordersOf(
    List<SObject> rows
  ) {
    List<LOBA_PR_Resultado.EncomendaFoto> orders = new List<LOBA_PR_Resultado.EncomendaFoto>();
    for (SObject row : rows) {
      LOBA_PR_Resultado.EncomendaFoto order = new LOBA_PR_Resultado.EncomendaFoto();
      order.id = row.Id;
      order.numero = (String) row.get('OrderNumber');
      order.estado = row.getPopulatedFieldsAsMap().containsKey('Status')
        ? (String) row.get('Status')
        : null;
      orders.add(order);
    }
    return orders;
  }

  /** The Order fields by lower-case name; null when the org has no Order object or the user cannot read it. */
  private static Map<String, Schema.SObjectField> orderFields() {
    try {
      Schema.DescribeSObjectResult order = Schema.describeSObjects(
        new List<String>{ 'Order' }
      )[0];
      return order.isAccessible() ? order.fields.getMap() : null;
    } catch (Exception e) {
      return null;
    }
  }
}
