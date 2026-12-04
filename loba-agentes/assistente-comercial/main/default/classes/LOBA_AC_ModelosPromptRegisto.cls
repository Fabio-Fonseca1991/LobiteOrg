/**
 * The prompt templates a client registered for the agent (LOBA_Modelo_Prompt__mdt), read and understood once for the
 * action that runs them (LOBA_AC_ModelosPrompt) and for the self-check (LOBA_AC_VerificarConfig). The product knows no
 * template's name or inputs: the client writes them in its records, so this class only parses what they say and finds a
 * template by the name a user or the model gave. An inactive record is invisible here, so it can never run.
 *
 * @example
 * List<LOBA_AC_ModelosPromptRegisto.Modelo> models = LOBA_AC_ModelosPromptRegisto.ativos();
 * List<LOBA_AC_ModelosPromptRegisto.Modelo> found = LOBA_AC_ModelosPromptRegisto.procurar(models, 'resumo');
 */
public with sharing class LOBA_AC_ModelosPromptRegisto {
  /** The records the tests give instead of the org's (custom metadata cannot be inserted in a test). Null: the org's. */
  @TestVisible
  private static List<LOBA_Modelo_Prompt__mdt> registos;

  /**
   * Whether the org's records are read when no test gave its own. Off under test: a package test that read a client
   * org's templates would give a different result in each org; it sees none. A test that proves the query turns it on.
   */
  @TestVisible
  private static Boolean useOrgRecords = !Test.isRunningTest();

  /** An input's API name: what the platform accepts and what the action can read back from a line. */
  private static final Pattern NOME = Pattern.compile('[A-Za-z][A-Za-z0-9_]*');

  /** One input of a template: its API name (without Input:) and what it is. */
  public class Entrada {
    public String nome;
    public String descricao;
  }

  /** One registered template as the client described it. */
  public class Modelo implements Comparable {
    /** The record's label, what the agent says. */
    public String etiqueta;
    /** The record's DeveloperName. */
    public String chave;
    /** The prompt template's API name: the record's field, else its DeveloperName. */
    public String api;
    /** When to use it, in the client's words. */
    public String quando;
    /** The inputs that parsed. */
    public List<Entrada> entradas = new List<Entrada>();
    /** The input lines that did not parse (no «=», a name that is not an identifier, or a name repeated). */
    public List<String> linhasInvalidas = new List<String>();

    public Integer compareTo(Object other) {
      Modelo that = (Modelo) other;
      Integer byLabel = LOBA_AC_Pesquisa.plain(etiqueta)
        .compareTo(LOBA_AC_Pesquisa.plain(that.etiqueta));
      return byLabel != 0 ? byLabel : chave.compareTo(that.chave);
    }
  }

  private LOBA_AC_ModelosPromptRegisto() {
    // Static methods only.
  }

  /**
   * The active registered templates, in label order.
   * @return The templates; empty when none is registered
   */
  public static List<Modelo> ativos() {
    List<Modelo> models = new List<Modelo>();
    // SOQL, not getAll(): getAll() cuts long text fields to 255 characters, which would cut the inputs. System mode:
    // the registry is the organisation's settings, read like the other LOBA settings; the template runs as the user.
    List<LOBA_Modelo_Prompt__mdt> rows = registos ?? lerDaOrg();
    for (LOBA_Modelo_Prompt__mdt row : rows) {
      if (row.LOBA_Ativo__c == true) {
        models.add(modelo(row));
      }
    }
    models.sort();
    return models;
  }

  private static List<LOBA_Modelo_Prompt__mdt> lerDaOrg() {
    if (!useOrgRecords) {
      return new List<LOBA_Modelo_Prompt__mdt>();
    }
    return [
      SELECT
        DeveloperName,
        MasterLabel,
        LOBA_Modelo__c,
        LOBA_Quando_Usar__c,
        LOBA_Entradas__c,
        LOBA_Ativo__c
      FROM LOBA_Modelo_Prompt__mdt
      WITH SYSTEM_MODE
    ];
  }

  private static Modelo modelo(LOBA_Modelo_Prompt__mdt row) {
    Modelo model = new Modelo();
    model.chave = row.DeveloperName;
    model.etiqueta = String.isBlank(row.MasterLabel)
      ? row.DeveloperName
      : row.MasterLabel;
    model.api = String.isBlank(row.LOBA_Modelo__c)
      ? row.DeveloperName
      : row.LOBA_Modelo__c.trim();
    model.quando = row.LOBA_Quando_Usar__c == null
      ? ''
      : row.LOBA_Quando_Usar__c.trim();
    Set<String> nomes = new Set<String>();
    for (String raw : (row.LOBA_Entradas__c ?? '').split('\n')) {
      String line = raw.trim();
      if (line == '') {
        continue;
      }
      String name = line.substringBefore('=').trim();
      if (name.toLowerCase().startsWith('input:')) {
        name = name.substring(6).trim();
      }
      if (
        !line.contains('=') ||
        !NOME.matcher(name).matches() ||
        nomes.contains(name.toLowerCase())
      ) {
        model.linhasInvalidas.add(line);
        continue;
      }
      nomes.add(name.toLowerCase());
      Entrada input = new Entrada();
      input.nome = name;
      input.descricao = line.substringAfter('=').trim();
      model.entradas.add(input);
    }
    return model;
  }

  /**
   * The templates a name fits. An exact match of the label, the DeveloperName or the template's API name (without case,
   * accents or underscores) wins; with none, a name contained in a label. Several matches stay several.
   * @param models The templates to search
   * @param name What the user or the model wrote
   * @return The matches; empty when none
   */
  public static List<Modelo> procurar(List<Modelo> models, String name) {
    String wanted = simple(name);
    List<Modelo> exact = new List<Modelo>();
    List<Modelo> partial = new List<Modelo>();
    for (Modelo model : models) {
      if (
        simple(model.etiqueta) == wanted ||
        simple(model.chave) == wanted ||
        simple(model.api) == wanted
      ) {
        exact.add(model);
      } else if (
        wanted.length() >= 3 &&
        (simple(model.etiqueta).contains(wanted) ||
        simple(model.chave).contains(wanted))
      ) {
        partial.add(model);
      }
    }
    return exact.isEmpty() ? partial : exact;
  }

  private static String simple(String text) {
    return LOBA_AC_Pesquisa.plain(text).replace('_', ' ').trim();
  }
}
