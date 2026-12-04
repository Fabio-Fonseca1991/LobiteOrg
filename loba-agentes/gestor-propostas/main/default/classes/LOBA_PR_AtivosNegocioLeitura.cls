/**
 * The reader behind LOBA_PR_AtivosNegocio: which settings say that an org keeps an asset on each line of a deal, the lines
 * of a deal with the asset each holds, and the sentences that show them. Read only, in user mode; no client's field is named
 * here: the lookup from the deal's line to the asset is LOBA_AC_Config.LINE_ASSET_FIELD, the asset's state is
 * LOBA_AC_Config.ASSET_STATE_FIELD and the further fields to show are LOBA_AC_Config.ASSET_EXTRA_FIELDS.
 *
 * The settings are read into a Config: the field names come from the schema (never from the user's text) and the query
 * is built from them. A Config can also be built by hand (the lookup, its relationship, the state field, the extras), which
 * is how an empty org, with no asset on its lines, tests the reading.
 */
public with sharing class LOBA_PR_AtivosNegocioLeitura {
  private static final Integer MAX_LINES = 200;

  /** How the org keeps assets on the lines of a deal. */
  public class Config {
    /** The lookup's API name on the deal's line, as the schema spells it. */
    public String campo;
    /** The lookup's relationship name (the line's asset). */
    public String relacao;
    /** True when the user may change the lookup. */
    public Boolean editavel = false;
    /** The asset's state field; null when the org keeps none (or the user cannot read it). */
    public Schema.DescribeFieldResult estado;
    /** The further asset fields to show, in the configured order. */
    public List<LOBA_AC_CamposExtra.Extra> extras = new List<LOBA_AC_CamposExtra.Extra>();
  }

  /** One line of the deal and the asset on it. */
  public class Linha {
    /** The line's number in the list, from 1. */
    public Integer numero;
    /** The OpportunityLineItem's Id. */
    public Id id;
    /** The line's product. */
    public Id produtoId;
    /** The product's name. */
    public String produto;
    /** The quantity. */
    public Decimal quantidade;
    /** The asset on the line; null when none. */
    public Id ativoId;
    /** The asset's name; null when none. */
    public String ativoNome;
    /** The asset's state as the user reads it (the picklist's label); null when none or blank. */
    public String estado;
    /** The further fields of the asset, as «Rótulo: valor». */
    public List<String> extras = new List<String>();
  }

  private LOBA_PR_AtivosNegocioLeitura() {
    // Static methods only.
  }

  /**
   * How the org keeps assets on deal lines, from its settings.
   * @return The settings; null when the org keeps none (no setting, or the field does not exist, is not a lookup to Asset
   *   or cannot be read by the user)
   */
  public static Config carregar() {
    String name = (LOBA_AC_Config.get(LOBA_AC_Config.LINE_ASSET_FIELD) ?? '')
      .trim();
    Schema.SObjectField token = name == ''
      ? null
      : Schema.SObjectType.OpportunityLineItem.fields.getMap().get(name);
    if (token == null) {
      return null;
    }
    Schema.DescribeFieldResult field = token.getDescribe();
    if (
      !field.isAccessible() ||
      field.getType() != Schema.DisplayType.REFERENCE ||
      !field.getReferenceTo().contains(Schema.Asset.SObjectType) ||
      field.getRelationshipName() == null
    ) {
      return null;
    }
    Config config = new Config();
    config.campo = field.getName();
    config.relacao = field.getRelationshipName();
    config.editavel = field.isUpdateable();
    String stateName = (LOBA_AC_Config.get(LOBA_AC_Config.ASSET_STATE_FIELD) ??
        '')
      .trim();
    Schema.SObjectField state = stateName == ''
      ? null
      : Schema.SObjectType.Asset.fields.getMap().get(stateName);
    config.estado = state != null && state.getDescribe().isAccessible()
      ? state.getDescribe()
      : null;
    config.extras = LOBA_AC_CamposExtra.resolve(
      'Asset',
      LOBA_AC_Config.ASSET_EXTRA_FIELDS
    );
    return config;
  }

  /**
   * The lines of a deal with the asset on each, oldest line first, read in user mode.
   * @param negocioId The deal
   * @param config How the org keeps assets (see carregar)
   * @return The lines, numbered from 1
   */
  public static List<Linha> ler(Id negocioId, Config config) {
    List<Linha> lines = new List<Linha>();
    for (
      SObject row : Database.queryWithBinds(
        query(config),
        new Map<String, Object>{ 'negocioId' => negocioId },
        AccessLevel.USER_MODE
      )
    ) {
      Linha line = new Linha();
      line.numero = lines.size() + 1;
      line.id = row.Id;
      line.produtoId = (Id) row.get('Product2Id');
      line.produto = (String) row.getSObject('Product2')?.get('Name');
      line.quantidade = (Decimal) row.get('Quantity');
      line.ativoId = (Id) row.get(config.campo);
      SObject asset = line.ativoId == null
        ? null
        : row.getSObject(config.relacao);
      if (asset != null) {
        line.ativoNome = (String) asset.get('Name');
        line.estado = config.estado == null
          ? null
          : LOBA_AC_CamposExtra.format(
              config.estado,
              asset.get(config.estado.getName())
            );
        line.extras = LOBA_AC_CamposExtra.lines(asset, config.extras);
      }
      lines.add(line);
    }
    return lines;
  }

  /**
   * An asset as the user reads it: its name, and in brackets its state and its further fields when it has any.
   * @param nome The asset's name
   * @param estado Its state as the user reads it; may be blank
   * @param extras Its further fields as «Rótulo: valor»; may be null
   * @return «Nome (estado; Rótulo: valor)»
   */
  public static String descrever(
    String nome,
    String estado,
    List<String> extras
  ) {
    List<String> details = new List<String>();
    if (String.isNotBlank(estado)) {
      details.add(estado);
    }
    details.addAll(extras ?? new List<String>());
    return details.isEmpty()
      ? nome
      : String.format(
          System.Label.LOBA_PR_AtivosNegocio_AtivoDetalhe,
          new List<String>{ nome, String.join(details, '; ') }
        );
  }

  /**
   * The line as one numbered sentence: its product, its quantity and its asset (or «sem ativo»).
   * @param line The line
   * @return «1. Produto × 2: AB-12 (Reservado)»
   */
  public static String texto(Linha line) {
    return String.format(
      System.Label.LOBA_PR_AtivosNegocio_VerLinha,
      new List<String>{
        String.valueOf(line.numero),
        line.produto ?? '',
        LOBA_PR_LinhasPedido.qty(line.quantidade),
        ativo(line)
      }
    );
  }

  /**
   * The asset on a line as the user reads it.
   * @param line The line
   * @return The asset described, or «sem ativo»
   */
  public static String ativo(Linha line) {
    return line.ativoId == null
      ? System.Label.LOBA_PR_AtivosNegocio_SemAtivo
      : descrever(line.ativoNome, line.estado, line.extras);
  }

  /**
   * The lines as numbered sentences, one per line.
   * @param lines The lines
   * @return The sentences, joined by new lines
   */
  public static String textos(List<Linha> lines) {
    List<String> text = new List<String>();
    for (Linha line : lines) {
      text.add(texto(line));
    }
    return String.join(text, '\n');
  }

  /**
   * How many lines hold an asset in each state, the biggest group first; lines without an asset last. Without a state
   * field the count is of lines with and without an asset.
   * @param lines The lines
   * @param config How the org keeps assets
   * @return «2 Reservado, 1 sem ativo»; empty for no lines
   */
  public static String contagem(List<Linha> lines, Config config) {
    Map<String, Integer> counts = new Map<String, Integer>();
    for (Linha line : lines) {
      String key = line.ativoId == null
        ? ''
        : config.estado == null ? ' ' : (line.estado ?? ' ');
      counts.put(key, (counts.get(key) ?? 0) + 1);
    }
    List<String> sortKeys = new List<String>();
    Map<String, String> textOf = new Map<String, String>();
    for (String key : counts.keySet()) {
      String count = String.valueOf(counts.get(key));
      String text = key == ''
        ? String.format(
            System.Label.LOBA_PR_Resultado_SemAtivo,
            new List<String>{ count }
          )
        : key == ' '
            ? String.format(
                System.Label.LOBA_PR_Resultado_ComAtivo,
                new List<String>{ count }
              )
            : String.format(
                System.Label.LOBA_PR_Resultado_ContagemEstado,
                new List<String>{ count, key }
              );
      String sortKey =
        (key == '' ? '1' : '0') +
        String.valueOf(1000000 - counts.get(key)) +
        text;
      sortKeys.add(sortKey);
      textOf.put(sortKey, text);
    }
    sortKeys.sort();
    List<String> texts = new List<String>();
    for (String sortKey : sortKeys) {
      texts.add(textOf.get(sortKey));
    }
    return String.join(texts, ', ');
  }

  /**
   * The deal's orders as one sentence («Encomendas do negócio: nº 1 (Draft), nº 2»), from the picture of the deal.
   * @param dealId The deal
   * @return The sentence; null when the deal has none or the user cannot read them
   */
  public static String encomendas(Id dealId) {
    return encomendas(LOBA_PR_Resultado.fotografar(dealId));
  }

  /**
   * The orders of a picture of a deal as one sentence.
   * @param picture The picture (LOBA_PR_Resultado.fotografar)
   * @return The sentence; null when the picture holds no orders or they could not be read
   */
  public static String encomendas(LOBA_PR_Resultado.Foto picture) {
    if (!picture.encomendasVisiveis || picture.encomendas.isEmpty()) {
      return null;
    }
    List<String> orders = new List<String>();
    for (LOBA_PR_Resultado.EncomendaFoto order : picture.encomendas) {
      orders.add(
        String.isBlank(order.estado)
          ? String.format(
              System.Label.LOBA_PR_AtivosNegocio_EncomendaSemEstado,
              new List<String>{ order.numero }
            )
          : String.format(
              System.Label.LOBA_PR_AtivosNegocio_EncomendaNumero,
              new List<String>{
                order.numero,
                LOBA_PR_ResultadoFoto.orderStateLabel(order.estado)
              }
            )
      );
    }
    return String.format(
      System.Label.LOBA_PR_AtivosNegocio_VerEncomendas,
      new List<String>{ String.join(orders, ', ') }
    );
  }

  // ─── Internals ───────────────────────────────────────────────────────

  /** The query of a deal's lines: the names come from the schema (see carregar), the deal is a bind. */
  private static String query(Config config) {
    List<String> fields = new List<String>{
      'Id',
      'Quantity',
      'Product2Id',
      'Product2.Name',
      config.campo,
      config.relacao + '.Name'
    };
    if (config.estado != null) {
      fields.add(config.relacao + '.' + config.estado.getName());
    }
    for (LOBA_AC_CamposExtra.Extra extra : config.extras) {
      fields.add(config.relacao + '.' + extra.path());
    }
    List<String> distinct = new List<String>();
    Set<String> seen = new Set<String>();
    for (String field : fields) {
      if (seen.add(field.toLowerCase())) {
        distinct.add(field);
      }
    }
    return 'SELECT ' +
      String.join(distinct, ', ') +
      ' FROM OpportunityLineItem WHERE OpportunityId = :negocioId ORDER BY CreatedDate, Id LIMIT ' +
      MAX_LINES;
  }
}
