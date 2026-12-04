/**
 * Agent action "LOBA AC Modelos de prompt": lets the agent use the prompt templates the client registered
 * (LOBA_Modelo_Prompt__mdt) without the product knowing any of them. Two modes. «listar» tells the agent which
 * templates exist, when to use each and what inputs each one needs. «executar» runs one with the inputs the user gave
 * and returns the text the template generated, unchanged.
 *
 * Only a registered, active template can run: the name the model sends is matched against the registered records and
 * never handed to the platform as it came, so a guessed name runs nothing. Every input must be one the record declares
 * and every declared input must be filled, so the agent asks the user for exactly what is missing. The run is the
 * platform's own action «generatePromptResponse», as the user, who needs Salesforce's permission set Prompt Template
 * User. It writes nothing.
 *
 * @example
 * modo = listar → «Resumo da visita: Usar depois de uma visita. Entradas: Notas (o que se disse na visita).»
 * modo = executar, modelo = «resumo da visita», entradas = «Notas=Gostaram da proposta» → texto = what the template wrote
 */
public with sharing class LOBA_AC_ModelosPrompt {
  public static final String MODE_LIST = 'listar';
  public static final String MODE_RUN = 'executar';

  /** The platform's refusal or failure, with its own message. */
  public class ModeloException extends Exception {
  }

  /**
   * Runs a prompt template. Virtual so a test can replace it: a scratch org has no prompt templates, and a real run
   * would call the platform.
   */
  public virtual class Executor {
    /**
     * @param modelo The prompt template's API name
     * @param entradas The inputs by API name, without the Input: prefix
     * @return The generated text
     * @throws ModeloException with the platform's message when the run fails
     */
    public virtual String executar(
      String modelo,
      Map<String, String> entradas
    ) {
      Invocable.Action action = Invocable.Action.createCustomAction(
        'generatePromptResponse',
        modelo
      );
      for (String name : entradas.keySet()) {
        action.setInvocationParameter('Input:' + name, entradas.get(name));
      }
      List<Invocable.Action.Result> results = action.invoke();
      if (results.isEmpty() || !results[0].isSuccess()) {
        List<String> messages = new List<String>();
        for (
          Invocable.Action.Error error : results.isEmpty()
            ? new List<Invocable.Action.Error>()
            : results[0].getErrors()
        ) {
          messages.add(error.getMessage());
        }
        throw new ModeloException(String.join(messages, ' '));
      }
      return (String) results[0].getOutputParameters().get('promptResponse');
    }
  }

  /** The runner; tests put a fake here. */
  @TestVisible
  private static Executor executor = new Executor();

  /** What to do and with which template. */
  public class Request {
    @InvocableVariable(
      label='Modo'
      description='«listar» para ver os modelos de prompt que existem e as entradas de cada um; «executar» para correr um. Vazio é «listar»'
    )
    public String modo;
    @InvocableVariable(
      label='Modelo'
      description='Só em «executar»: o nome do modelo de prompt, como o utilizador ou a lista o escreveram'
    )
    public String modelo;
    @InvocableVariable(
      label='Entradas'
      description='Só em «executar»: uma entrada por linha, no formato Nome=valor, com os nomes que a lista mostra; um valor pode ter várias linhas'
    )
    public String entradas;
  }

  /** The list, the generated text, or why it could not run. */
  public class Response {
    @InvocableVariable(
      label='Sucesso'
      description='Verdadeiro quando a lista ou o modelo correu; falso quando há um erro para explicar ao utilizador'
    )
    public Boolean sucesso = false;
    @InvocableVariable(
      label='Erro'
      description='O que falhou ou o que falta, em português; vazio quando correu'
    )
    public String erro;
    @InvocableVariable(
      label='Texto'
      description='Em «listar», uma linha por modelo com quando usar e as entradas; em «executar», o texto que o modelo gerou, tal como veio'
    )
    public String texto;
    @InvocableVariable(
      label='Quantidade'
      description='Quantos modelos de prompt estão registados e ativos'
    )
    public Integer quantidade = 0;
    @InvocableVariable(
      label='Modelo corrido'
      description='Em «executar», o nome do modelo que correu'
    )
    public String modelo;
    @InvocableVariable(
      label='Candidatos'
      description='Quando o nome serve a vários modelos, um por linha, para o utilizador escolher'
    )
    public String candidatos;
  }

  private LOBA_AC_ModelosPrompt() {
    // Static methods only.
  }

  /**
   * The action: one answer per request, in order.
   * @param requests At least one
   * @return The answers
   */
  @InvocableMethod(
    label='LOBA AC Modelos de prompt'
    description='Lista os modelos de prompt que a organização registou para o agente usar (quando usar cada um e as entradas que pede) e corre um deles com as entradas do utilizador, devolvendo o texto gerado. Só corre modelos registados.'
    category='LOBA'
  )
  public static List<Response> usar(List<Request> requests) {
    List<LOBA_AC_ModelosPromptRegisto.Modelo> models = LOBA_AC_ModelosPromptRegisto.ativos();
    List<Response> responses = new List<Response>();
    for (Request request : requests ?? new List<Request>()) {
      Response response = new Response();
      response.quantidade = models.size();
      String mode = LOBA_AC_Pesquisa.plain(request?.modo).trim();
      if (mode == '' || mode == MODE_LIST) {
        listar(models, response);
      } else if (mode == MODE_RUN) {
        executar(models, request, response);
      } else {
        response.erro = String.format(
          System.Label.LOBA_AC_Modelos_ModoInvalido,
          new List<String>{ request.modo }
        );
      }
      responses.add(response);
    }
    return responses;
  }

  private static void listar(
    List<LOBA_AC_ModelosPromptRegisto.Modelo> models,
    Response response
  ) {
    response.sucesso = true;
    if (models.isEmpty()) {
      response.texto = System.Label.LOBA_AC_Modelos_Nenhum;
      return;
    }
    List<String> lines = new List<String>();
    for (LOBA_AC_ModelosPromptRegisto.Modelo model : models) {
      lines.add(
        model.entradas.isEmpty()
          ? String.format(
              System.Label.LOBA_AC_Modelos_LinhaSemEntradas,
              new List<String>{ model.etiqueta, model.quando }
            )
          : String.format(
              System.Label.LOBA_AC_Modelos_Linha,
              new List<String>{
                model.etiqueta,
                model.quando,
                describe(model.entradas)
              }
            )
      );
    }
    response.texto = String.join(lines, '\n');
  }

  private static void executar(
    List<LOBA_AC_ModelosPromptRegisto.Modelo> models,
    Request request,
    Response response
  ) {
    if (String.isBlank(request.modelo)) {
      response.erro = System.Label.LOBA_AC_Modelos_SemNome;
      return;
    }
    List<LOBA_AC_ModelosPromptRegisto.Modelo> found = LOBA_AC_ModelosPromptRegisto.procurar(
      models,
      request.modelo
    );
    if (found.size() != 1) {
      refuseName(models, found, request.modelo, response);
      return;
    }
    LOBA_AC_ModelosPromptRegisto.Modelo model = found[0];
    if (!model.linhasInvalidas.isEmpty()) {
      // A broken record would run without an input the client meant to require.
      response.erro = String.format(
        System.Label.LOBA_AC_Modelos_RegistoInvalido,
        new List<String>{
          model.etiqueta,
          String.join(model.linhasInvalidas, ' | ')
        }
      );
      return;
    }
    LOBA_AC_ModelosPromptEntradas given = LOBA_AC_ModelosPromptEntradas.ler(
      request.entradas,
      model.entradas
    );
    if (!given.desconhecidas.isEmpty()) {
      response.erro = String.format(
        System.Label.LOBA_AC_Modelos_EntradaDesconhecida,
        new List<String>{
          model.etiqueta,
          String.join(given.desconhecidas, ', '),
          nomes(model.entradas)
        }
      );
      return;
    }
    List<LOBA_AC_ModelosPromptRegisto.Entrada> missing = new List<LOBA_AC_ModelosPromptRegisto.Entrada>();
    for (LOBA_AC_ModelosPromptRegisto.Entrada input : model.entradas) {
      if (String.isBlank(given.valores.get(input.nome))) {
        missing.add(input);
      }
    }
    if (!missing.isEmpty()) {
      response.erro = String.format(
        System.Label.LOBA_AC_Modelos_EntradaFalta,
        new List<String>{ model.etiqueta, describe(missing) }
      );
      return;
    }
    response.modelo = model.etiqueta;
    try {
      String text = executor.executar(model.api, given.valores);
      if (String.isBlank(text)) {
        response.erro = String.format(
          System.Label.LOBA_AC_Modelos_SemTexto,
          new List<String>{ model.etiqueta }
        );
        return;
      }
      response.texto = text;
      response.sucesso = true;
    } catch (Exception failure) {
      response.erro = String.format(
        System.Label.LOBA_AC_Modelos_Falhou,
        new List<String>{ model.etiqueta, failure.getMessage() }
      );
    }
  }

  /** No template, or several, fit the name. */
  private static void refuseName(
    List<LOBA_AC_ModelosPromptRegisto.Modelo> models,
    List<LOBA_AC_ModelosPromptRegisto.Modelo> found,
    String name,
    Response response
  ) {
    List<String> labels = new List<String>();
    for (
      LOBA_AC_ModelosPromptRegisto.Modelo model : found.isEmpty()
        ? models
        : found
    ) {
      labels.add(model.etiqueta);
    }
    if (!found.isEmpty()) {
      response.erro = String.format(
        System.Label.LOBA_AC_Modelos_Varios,
        new List<String>{ name }
      );
      response.candidatos = String.join(labels, '\n');
    } else if (models.isEmpty()) {
      response.erro = String.format(
        System.Label.LOBA_AC_Modelos_NaoExisteNenhum,
        new List<String>{ name }
      );
    } else {
      response.erro = String.format(
        System.Label.LOBA_AC_Modelos_NaoExiste,
        new List<String>{ name, String.join(labels, ', ') }
      );
    }
  }

  private static String describe(
    List<LOBA_AC_ModelosPromptRegisto.Entrada> inputs
  ) {
    List<String> parts = new List<String>();
    for (LOBA_AC_ModelosPromptRegisto.Entrada input : inputs) {
      parts.add(
        String.format(
          System.Label.LOBA_AC_Modelos_Entrada,
          new List<String>{ input.nome, input.descricao }
        )
      );
    }
    return String.join(parts, '; ');
  }

  private static String nomes(
    List<LOBA_AC_ModelosPromptRegisto.Entrada> inputs
  ) {
    List<String> names = new List<String>();
    for (LOBA_AC_ModelosPromptRegisto.Entrada input : inputs) {
      names.add(input.nome);
    }
    return String.join(names, ', ');
  }
}
