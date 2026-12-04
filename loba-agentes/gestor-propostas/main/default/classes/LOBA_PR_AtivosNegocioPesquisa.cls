/**
 * The matching behind LOBA_PR_AtivosNegocio: which line of a deal the user means (its number, or words of its product) and
 * which asset he means (words of its name or serial number, among the assets of the line's product that he can read).
 * Without case or accents, with the words in any order. When the words fit none or several, the answer is the question to
 * ask, in plain pt-PT, with the options. The reading of the assets is read only, in user mode; the matching itself is on
 * plain lists, so it is tested with hand-built data.
 */
public with sharing class LOBA_PR_AtivosNegocioPesquisa {
  /** At most this many options are listed in a question. */
  public static final Integer MAX_OPTIONS = 5;
  private static final Integer MAX_ASSETS = 2000;
  private static final Integer MIN_ANYWHERE = 3;
  private static final Pattern LINE_NUMBER = Pattern.compile(
    '^(?:(?:linha|line)\\s*)?(?:(?:n|no|numero|num)\\s*)?(\\d{1,4})$'
  );

  /** The line the words meant, or the question to ask. */
  public class EscolhaLinha {
    /** The line; null when the words did not settle on exactly one. */
    public LOBA_PR_AtivosNegocioLeitura.Linha linha;
    /** The question or the refusal, in pt-PT; null when there is a line. */
    public String erro;
  }

  /** An asset the user may pick. */
  public class Opcao {
    /** The Asset's Id. */
    public Id id;
    /** The asset's name. */
    public String nome;
    /** The asset's serial number; may be blank. */
    public String serie;
    /** The asset's state as the user reads it; may be blank. */
    public String estado;

    /** @return The asset as the user reads it: its name and, in brackets, its state */
    public String texto() {
      return LOBA_PR_AtivosNegocioLeitura.descrever(nome, estado, null);
    }
  }

  /** The asset the words meant, or the question to ask. */
  public class EscolhaAtivo {
    /** The asset; null when the words did not settle on exactly one. */
    public Opcao ativo;
    /** The question or the refusal, in pt-PT; null when there is an asset. */
    public String erro;
    /** The options the question lists (at most MAX_OPTIONS); empty when there is an asset. */
    public List<Opcao> candidatos = new List<Opcao>();
  }

  private LOBA_PR_AtivosNegocioPesquisa() {
    // Static methods only.
  }

  /**
   * The line the user means. A number picks the line in the list; words must fit the product of exactly one line; with no
   * words a deal with one line gives that line.
   * @param linhas The deal's lines
   * @param palavras What the user said; may be blank
   * @return The line, or the question to ask
   */
  public static EscolhaLinha linha(
    List<LOBA_PR_AtivosNegocioLeitura.Linha> linhas,
    String palavras
  ) {
    EscolhaLinha choice = new EscolhaLinha();
    String wanted = key(palavras);
    if (wanted == '' && linhas.size() == 1) {
      choice.linha = linhas[0];
      return choice;
    }
    if (wanted == '') {
      choice.erro = String.format(
        System.Label.LOBA_PR_AtivosNegocio_LinhaPedir,
        new List<String>{ LOBA_PR_AtivosNegocioLeitura.textos(linhas) }
      );
      return choice;
    }
    Matcher position = LINE_NUMBER.matcher(wanted);
    if (position.matches()) {
      Integer index = Integer.valueOf(position.group(1));
      if (index >= 1 && index <= linhas.size()) {
        choice.linha = linhas[index - 1];
        return choice;
      }
    }
    List<LOBA_PR_AtivosNegocioLeitura.Linha> hits = new List<LOBA_PR_AtivosNegocioLeitura.Linha>();
    for (LOBA_PR_AtivosNegocioLeitura.Linha line : linhas) {
      if (containsAll(key(line.produto), wanted)) {
        hits.add(line);
      }
    }
    if (hits.size() == 1) {
      choice.linha = hits[0];
    } else if (hits.isEmpty()) {
      choice.erro = String.format(
        System.Label.LOBA_PR_AtivosNegocio_LinhaNenhuma,
        new List<String>{
          palavras.trim(),
          LOBA_PR_AtivosNegocioLeitura.textos(linhas)
        }
      );
    } else {
      choice.erro = String.format(
        System.Label.LOBA_PR_AtivosNegocio_LinhaVarias,
        new List<String>{
          palavras.trim(),
          LOBA_PR_AtivosNegocioLeitura.textos(hits)
        }
      );
    }
    return choice;
  }

  /**
   * The asset the user means among those of the line's product. The whole name or serial number wins over a part of it;
   * otherwise every word must be in the name or the serial number. No words: the first options are listed. None fits or
   * several do: the question, with at most MAX_OPTIONS options.
   * @param opcoes The assets of the line's product that the user can read
   * @param palavras What the user said; may be blank
   * @param produto The line's product, for the sentences
   * @return The asset, or the question to ask
   */
  public static EscolhaAtivo ativo(
    List<Opcao> opcoes,
    String palavras,
    String produto
  ) {
    EscolhaAtivo choice = new EscolhaAtivo();
    String wanted = key(palavras);
    if (opcoes.isEmpty()) {
      choice.erro = String.format(
        System.Label.LOBA_PR_AtivosNegocio_AtivoSemOpcoes,
        new List<String>{ produto ?? '' }
      );
      return choice;
    }
    List<Opcao> hits = wanted == '' ? opcoes : exact(opcoes, wanted);
    if (hits.isEmpty()) {
      for (Opcao option : opcoes) {
        if (
          containsAll(key(option.nome + ' ' + (option.serie ?? '')), wanted)
        ) {
          hits.add(option);
        }
      }
    }
    if (hits.size() == 1) {
      choice.ativo = hits[0];
      return choice;
    }
    if (hits.isEmpty()) {
      choice.erro = String.format(
        System.Label.LOBA_PR_AtivosNegocio_AtivoNenhum,
        new List<String>{ produto ?? '', palavras.trim() }
      );
      return choice;
    }
    for (Opcao option : hits) {
      if (choice.candidatos.size() < MAX_OPTIONS) {
        choice.candidatos.add(option);
      }
    }
    choice.erro = wanted == ''
      ? String.format(
          System.Label.LOBA_PR_AtivosNegocio_AtivoPedir,
          new List<String>{ produto ?? '', textos(choice.candidatos) }
        )
      : String.format(
          System.Label.LOBA_PR_AtivosNegocio_AtivoVarios,
          new List<String>{
            produto ?? '',
            palavras.trim(),
            textos(choice.candidatos)
          }
        );
    return choice;
  }

  /**
   * The assets of a product that the user can read, with their state, by name.
   * @param produtoId The line's product
   * @param config How the org keeps assets (the state field is read from it)
   * @return The assets, at most 2000
   */
  public static List<Opcao> ativosDoProduto(
    Id produtoId,
    LOBA_PR_AtivosNegocioLeitura.Config config
  ) {
    List<Opcao> options = new List<Opcao>();
    for (
      SObject row : Database.queryWithBinds(
        query(config) +
          ' WHERE Product2Id = :produtoId ORDER BY Name, Id LIMIT ' +
          MAX_ASSETS,
        new Map<String, Object>{ 'produtoId' => produtoId },
        AccessLevel.USER_MODE
      )
    ) {
      options.add(toOption(row, config));
    }
    return options;
  }

  /**
   * One asset by Id, as an option, read in user mode.
   * @param ativoId The asset
   * @param config How the org keeps assets
   * @return The asset; null when it is gone or the user cannot read it
   */
  public static Opcao ativoPorId(
    Id ativoId,
    LOBA_PR_AtivosNegocioLeitura.Config config
  ) {
    List<SObject> rows = Database.queryWithBinds(
      query(config) + ' WHERE Id = :ativoId',
      new Map<String, Object>{ 'ativoId' => ativoId },
      AccessLevel.USER_MODE
    );
    return rows.isEmpty() ? null : toOption(rows[0], config);
  }

  // ─── Internals ───────────────────────────────────────────────────────

  /** The start of an asset query: the names come from the schema (see LOBA_PR_AtivosNegocioLeitura.carregar). */
  private static String query(LOBA_PR_AtivosNegocioLeitura.Config config) {
    List<String> fields = new List<String>{ 'Id', 'Name', 'SerialNumber' };
    if (config.estado != null && config.estado.getName() != 'SerialNumber') {
      fields.add(config.estado.getName());
    }
    return 'SELECT ' + String.join(fields, ', ') + ' FROM Asset';
  }

  private static Opcao toOption(
    SObject row,
    LOBA_PR_AtivosNegocioLeitura.Config config
  ) {
    Opcao option = new Opcao();
    option.id = row.Id;
    option.nome = (String) row.get('Name');
    option.serie = (String) row.get('SerialNumber');
    option.estado = config.estado == null
      ? null
      : LOBA_AC_CamposExtra.format(
          config.estado,
          row.get(config.estado.getName())
        );
    return option;
  }

  private static String textos(List<Opcao> options) {
    List<String> text = new List<String>();
    for (Opcao option : options) {
      text.add(option.texto());
    }
    return String.join(text, ', ');
  }

  /** The assets whose whole name or serial number is what the user said. */
  private static List<Opcao> exact(List<Opcao> options, String wanted) {
    List<Opcao> hits = new List<Opcao>();
    for (Opcao option : options) {
      if (key(option.nome) == wanted || key(option.serie) == wanted) {
        hits.add(option);
      }
    }
    return hits;
  }

  /**
   * True when every word of the wanted text is in the text: a word of three letters or more anywhere in it, a shorter one
   * at the start of one of its words (so «a» does not fit every product with an «a» in it).
   */
  private static Boolean containsAll(String text, String wanted) {
    if (wanted == '') {
      return false;
    }
    Set<String> tokens = new Set<String>(text.split(' '));
    for (String word : wanted.split(' ')) {
      Boolean found = word.length() >= MIN_ANYWHERE && text.contains(word);
      for (String token : tokens) {
        found = found || token.startsWith(word);
      }
      if (!found) {
        return false;
      }
    }
    return true;
  }

  /** Letters and digits in lower case without accents, one space between words: «BC-54-QM» is «bc 54 qm». */
  private static String key(String text) {
    return LOBA_AC_Pesquisa.plain(text).replaceAll('[^a-z0-9]+', ' ').trim();
  }
}
