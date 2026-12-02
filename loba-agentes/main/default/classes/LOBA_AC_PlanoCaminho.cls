/**
 * Field paths of a planner source against describe: which path is readable and filterable, what type it has, and how a
 * record's value at a path is shown in a text. Everything a source row names (a filter's field, the date field, the
 * link, the place, the paths of the subject and reason templates) goes through here, so the names that reach a query
 * are the ones describe spells and the fields the running user can read. A path has at most two relationship hops; a
 * relationship that points to several objects (What, Who, Owner) only ends in Name.
 *
 * @example
 * LOBA_AC_PlanoCaminho.Resolvido field = LOBA_AC_PlanoCaminho.resolver(
 *   LOBA_AC_PlanoCaminho.objeto('Opportunity'),
 *   'account.name'
 * );
 * // field.soql = 'Account.Name'
 */
public with sharing class LOBA_AC_PlanoCaminho {
  /** A row problem: its message is a pt-PT sentence for the administrator. */
  public class FonteException extends Exception {
  }

  /** What a field is, for the filter and for showing a value. */
  public enum TipoCampo {
    TEXTO,
    LISTA,
    BOOLEANO,
    NUMERO,
    DATA,
    DATAHORA,
    REFERENCIA,
    OUTRO
  }

  /** A path resolved against describe. */
  public class Resolvido {
    /** The path as describe spells it, ready for a query. */
    public String soql;
    public TipoCampo tipo = TipoCampo.OUTRO;
    /** INTEGER or LONG for a whole-number field (a query binds it as Integer or Long, not Decimal); null otherwise. */
    public Schema.DisplayType inteiro;
    /** The final field can be used in a filter. */
    public Boolean filtravel = false;
    /** The path ends in the Name of a relationship that points to several objects. */
    public Boolean polimorfico = false;
    /** The objects a reference field points to (an Id field points to its own object). */
    public Set<Schema.SObjectType> alvos = new Set<Schema.SObjectType>();
    /** Active picklist values by lower-case API value. */
    public Map<String, String> ativos = new Map<String, String>();
    /** Picklist labels by API value. */
    public Map<String, String> etiquetas = new Map<String, String>();
    /** For a reference field, the name of its relationship (Account for AccountId); null otherwise. */
    public String relacao;
  }

  /** Where a row's item is linked: the path of the linked record's Id and of its name. */
  public class Ligacao {
    public String idCaminho;
    /** Null when the linked record's name is not readable. */
    public String nomeCaminho;
  }

  private static final Pattern PATH = Pattern.compile(
    '^[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z][A-Za-z0-9_]*)*$'
  );

  private static Map<String, Schema.DescribeSObjectResult> objects = new Map<String, Schema.DescribeSObjectResult>();
  private static Map<String, Map<String, Schema.DescribeFieldResult>> relations = new Map<String, Map<String, Schema.DescribeFieldResult>>();
  private static Map<String, Resolvido> resolved = new Map<String, Resolvido>();

  /**
   * The describe of an object the user can read and query.
   * @param nome API name of the object
   * @return Its describe
   * @throws FonteException When the object does not exist, is not accessible or cannot be queried
   */
  public static Schema.DescribeSObjectResult objeto(String nome) {
    String key = UserInfo.getUserId() + '|' + (nome ?? '').trim().toLowerCase();
    Schema.DescribeSObjectResult found = objects.get(key);
    if (found == null && String.isNotBlank(key)) {
      try {
        found = Schema.describeSObjects(new List<String>{ nome.trim() })[0];
      } catch (Exception e) {
        found = null;
      }
    }
    if (found == null || !found.isAccessible() || !found.isQueryable()) {
      throw new FonteException(
        String.format(
          System.Label.LOBA_AC_Plano_FonteObjeto,
          new List<String>{ nome }
        )
      );
    }
    objects.put(key, found);
    return found;
  }

  /**
   * Resolves a path (Field, Relation.Field or Relation.Relation.Field) on an object.
   * @param raiz The object the path starts at
   * @param caminho The path, in any case
   * @return What describe says about it
   * @throws FonteException When the path is unknown, inaccessible or has more than two hops
   */
  public static Resolvido resolver(
    Schema.DescribeSObjectResult raiz,
    String caminho
  ) {
    String key =
      UserInfo.getUserId() +
      '|' +
      raiz.getName() +
      '|' +
      (caminho ?? '').trim().toLowerCase();
    Resolvido cached = resolved.get(key);
    if (cached == null) {
      cached = resolve(raiz, (caminho ?? '').trim());
      resolved.put(key, cached);
    }
    return cached;
  }

  /**
   * Whether a text is a well-formed path (letters, digits, underscores and dots), whatever the org has.
   * @param caminho Any text
   * @return True when it has the shape of a path
   */
  public static Boolean isPath(String caminho) {
    return String.isNotBlank(caminho) && PATH.matcher(caminho.trim()).matches();
  }

  /**
   * Where a row's item is linked. A blank link is the record itself, or, for an Event or Task, its own WhatId and WhoId.
   * A link is a reference field («AccountId», «Quote.OpportunityId») or its relationship («Account»).
   * @param raiz The row's object
   * @param ligacao The row's link; blank for the default
   * @return One link, or two (WhatId and WhoId)
   * @throws FonteException When the link does not resolve
   */
  public static List<Ligacao> ligacoes(
    Schema.DescribeSObjectResult raiz,
    String ligacao
  ) {
    List<Ligacao> links = new List<Ligacao>();
    if (String.isBlank(ligacao)) {
      Map<String, Schema.SObjectField> fields = raiz.fields.getMap();
      if (fields.containsKey('whatid') && fields.containsKey('whoid')) {
        links.add(link(raiz, 'WhatId'));
        links.add(link(raiz, 'WhoId'));
      } else {
        if (!linkable().contains(raiz.getSObjectType())) {
          throw new FonteException(
            String.format(
              System.Label.LOBA_AC_Plano_FonteLigacao,
              new List<String>{ 'Id', raiz.getName() }
            )
          );
        }
        Ligacao own = new Ligacao();
        own.idCaminho = 'Id';
        own.nomeCaminho = readable(raiz, 'Name') ? 'Name' : null;
        links.add(own);
      }
      return links;
    }
    try {
      links.add(link(raiz, ligacao.trim()));
    } catch (FonteException e) {
      links.add(linkByRelation(raiz, ligacao.trim()));
    }
    return links;
  }

  /**
   * The paths of the item's account: the object itself for an Account, else AccountId and Account.Name when the object
   * has them.
   * @param raiz The row's object
   * @return Two paths (Id, name), or an empty list when the object has no account
   */
  public static List<String> contaCaminhos(Schema.DescribeSObjectResult raiz) {
    if (raiz.getName() == 'Account') {
      return new List<String>{ 'Id', 'Name' };
    }
    if (readable(raiz, 'AccountId') && readable(raiz, 'Account.Name')) {
      Resolvido parentAccount = resolver(raiz, 'AccountId');
      if (parentAccount.alvos.contains(Account.SObjectType)) {
        return new List<String>{ 'AccountId', 'Account.Name' };
      }
    }
    return new List<String>();
  }

  /**
   * The paths the object's coordinates are read from, latitude then longitude.
   * @param raiz The row's object
   * @return Two paths, or an empty list when none is readable
   */
  public static List<String> geoCaminhos(Schema.DescribeSObjectResult raiz) {
    List<List<String>> options = new List<List<String>>{
      new List<String>{ 'BillingLatitude', 'BillingLongitude' },
      new List<String>{ 'Latitude', 'Longitude' },
      new List<String>{ 'Account.BillingLatitude', 'Account.BillingLongitude' }
    };
    for (List<String> option : options) {
      // An object other than an Account has no billing address of its own that counts (a Quote's is its own, often
      // blank): its coordinates are its account's.
      if (option[0] == 'BillingLatitude' && raiz.getName() != 'Account') {
        continue;
      }
      if (readable(raiz, option[0]) && readable(raiz, option[1])) {
        return option;
      }
    }
    return new List<String>();
  }

  // ─── Describe ────────────────────────────────────────────────────────

  private static Resolvido resolve(
    Schema.DescribeSObjectResult raiz,
    String caminho
  ) {
    if (!isPath(caminho)) {
      throw fieldError(caminho, raiz);
    }
    List<String> parts = caminho.split('\\.');
    if (parts.size() > 3) {
      throw new FonteException(
        String.format(
          System.Label.LOBA_AC_Plano_FonteCaminhoLongo,
          new List<String>{ caminho }
        )
      );
    }
    Schema.DescribeSObjectResult current = raiz;
    List<String> spelled = new List<String>();
    for (Integer i = 0; i < parts.size() - 1; i++) {
      Schema.DescribeFieldResult relation = relationsOf(current)
        .get(parts[i].toLowerCase());
      if (relation == null || !relation.isAccessible()) {
        throw fieldError(caminho, current);
      }
      List<Schema.SObjectType> targets = relation.getReferenceTo();
      spelled.add(relation.getRelationshipName());
      if (
        targets.size() != 1 ||
        relation.isNamePointing() ||
        parts[i].equalsIgnoreCase('Owner')
      ) {
        return polymorphicName(caminho, parts, i, spelled);
      }
      current = targets[0].getDescribe();
      if (!current.isAccessible()) {
        throw fieldError(caminho, current);
      }
    }
    Schema.SObjectField field = current.fields.getMap()
      .get(parts[parts.size() - 1].toLowerCase());
    if (field == null || !field.getDescribe().isAccessible()) {
      throw fieldError(caminho, current);
    }
    Schema.DescribeFieldResult described = field.getDescribe();
    spelled.add(described.getName());
    return described(described, current, String.join(spelled, '.'));
  }

  private static Resolvido polymorphicName(
    String caminho,
    List<String> parts,
    Integer hop,
    List<String> spelled
  ) {
    if (hop != parts.size() - 2 || !parts[hop + 1].equalsIgnoreCase('Name')) {
      throw new FonteException(
        String.format(
          System.Label.LOBA_AC_Plano_FonteCaminhoPoli,
          new List<String>{ caminho }
        )
      );
    }
    Resolvido name = new Resolvido();
    spelled.add('Name');
    name.soql = String.join(spelled, '.');
    name.tipo = TipoCampo.TEXTO;
    name.filtravel = true;
    name.polimorfico = true;
    return name;
  }

  private static Resolvido described(
    Schema.DescribeFieldResult field,
    Schema.DescribeSObjectResult owner,
    String soql
  ) {
    Resolvido result = new Resolvido();
    result.soql = soql;
    result.tipo = tipoDe(field.getType());
    if (
      field.getType() == Schema.DisplayType.INTEGER ||
      field.getType() == Schema.DisplayType.LONG
    ) {
      result.inteiro = field.getType();
    }
    result.filtravel = field.isFilterable() && result.tipo != TipoCampo.OUTRO;
    if (result.tipo == TipoCampo.REFERENCIA) {
      result.relacao = field.getRelationshipName();
      if (field.getType() == Schema.DisplayType.ID) {
        result.alvos.add(owner.getSObjectType());
      } else {
        result.alvos.addAll(field.getReferenceTo());
      }
    }
    if (result.tipo == TipoCampo.LISTA) {
      for (Schema.PicklistEntry entry : field.getPicklistValues()) {
        if (entry.isActive()) {
          result.ativos.put(entry.getValue().toLowerCase(), entry.getValue());
          result.etiquetas.put(entry.getValue(), entry.getLabel());
        }
      }
    }
    return result;
  }

  private static TipoCampo tipoDe(Schema.DisplayType type) {
    switch on type {
      when STRING, TEXTAREA, EMAIL, PHONE, URL, COMBOBOX {
        return TipoCampo.TEXTO;
      }
      when PICKLIST {
        return TipoCampo.LISTA;
      }
      when BOOLEAN {
        return TipoCampo.BOOLEANO;
      }
      when INTEGER, LONG, DOUBLE, CURRENCY, PERCENT {
        return TipoCampo.NUMERO;
      }
      when DATE {
        return TipoCampo.DATA;
      }
      when DATETIME {
        return TipoCampo.DATAHORA;
      }
      when REFERENCE, ID {
        return TipoCampo.REFERENCIA;
      }
      when else {
        return TipoCampo.OUTRO;
      }
    }
  }

  private static Map<String, Schema.DescribeFieldResult> relationsOf(
    Schema.DescribeSObjectResult owner
  ) {
    String key = UserInfo.getUserId() + '|' + owner.getName();
    Map<String, Schema.DescribeFieldResult> found = relations.get(key);
    if (found == null) {
      found = new Map<String, Schema.DescribeFieldResult>();
      for (Schema.SObjectField field : owner.fields.getMap().values()) {
        Schema.DescribeFieldResult described = field.getDescribe();
        if (described.getRelationshipName() != null) {
          found.put(described.getRelationshipName().toLowerCase(), described);
        }
      }
      relations.put(key, found);
    }
    return found;
  }

  private static FonteException fieldError(
    String caminho,
    Schema.DescribeSObjectResult owner
  ) {
    return new FonteException(
      String.format(
        System.Label.LOBA_AC_Plano_FonteCaminho,
        new List<String>{ caminho, owner.getName() }
      )
    );
  }

  private static Boolean readable(
    Schema.DescribeSObjectResult raiz,
    String caminho
  ) {
    try {
      resolver(raiz, caminho);
      return true;
    } catch (FonteException e) {
      return false;
    }
  }

  // ─── Links ───────────────────────────────────────────────────────────

  private static Set<Schema.SObjectType> linkableTypes;

  /** What a task or event can be linked to: its WhatId targets, and a contact or lead for the person. */
  private static Set<Schema.SObjectType> linkable() {
    if (linkableTypes == null) {
      linkableTypes = new Set<Schema.SObjectType>{
        Contact.SObjectType,
        Lead.SObjectType
      };
      linkableTypes.addAll(Task.WhatId.getDescribe().getReferenceTo());
    }
    return linkableTypes;
  }

  private static Ligacao link(Schema.DescribeSObjectResult raiz, String path) {
    Resolvido id = resolver(raiz, path);
    if (id.tipo != TipoCampo.REFERENCIA) {
      throw fieldError(path, raiz);
    }
    for (Schema.SObjectType target : id.alvos) {
      if (!linkable().contains(target)) {
        throw fieldError(path, raiz);
      }
    }
    Ligacao link = new Ligacao();
    link.idCaminho = id.soql;
    if (id.relacao != null) {
      String base = id.soql.contains('.')
        ? id.soql.substringBeforeLast('.') + '.'
        : '';
      String name = base + id.relacao + '.Name';
      link.nomeCaminho = readable(raiz, name)
        ? resolver(raiz, name).soql
        : null;
    }
    return link;
  }

  private static Ligacao linkByRelation(
    Schema.DescribeSObjectResult raiz,
    String path
  ) {
    try {
      List<String> parts = path.split('\\.');
      String last = parts.remove(parts.size() - 1);
      Schema.DescribeSObjectResult parent = raiz;
      for (String hop : parts) {
        Schema.DescribeFieldResult relation = relationsOf(parent)
          .get(hop.toLowerCase());
        if (relation == null || relation.getReferenceTo().size() != 1) {
          throw fieldError(path, parent);
        }
        parent = relation.getReferenceTo()[0].getDescribe();
      }
      Schema.DescribeFieldResult reference = relationsOf(parent)
        .get(last.toLowerCase());
      if (reference == null) {
        throw fieldError(path, parent);
      }
      parts.add(reference.getName());
      return link(raiz, String.join(parts, '.'));
    } catch (FonteException e) {
      throw new FonteException(
        String.format(
          System.Label.LOBA_AC_Plano_FonteLigacao,
          new List<String>{ path, raiz.getName() }
        )
      );
    }
  }
}
