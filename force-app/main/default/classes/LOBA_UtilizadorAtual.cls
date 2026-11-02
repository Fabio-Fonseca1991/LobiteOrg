/**
 * "LOBA Utilizador atual" for both agents: the first name of the user talking to them, read once per conversation so
 * a greeting answers «Olá, Ricardo!» (the panel's welcome message is rendered before any variable is set).
 */
public with sharing class LOBA_UtilizadorAtual {
  /**
   * The user's name.
   */
  public class Response {
    @InvocableVariable(
      label='Primeiro nome'
      description='Primeiro nome do utilizador com sessão iniciada; o apelido se não tiver primeiro nome'
    )
    public String primeiroNome;
  }

  /**
   * Reads the name of the user running the agent.
   * @return One response with his first name
   */
  @InvocableMethod(
    label='LOBA Utilizador atual'
    description='Devolve o primeiro nome do utilizador com sessão iniciada, para o cumprimentar pelo nome.'
    category='LOBA'
  )
  public static List<Response> ler() {
    Response response = new Response();
    response.primeiroNome = String.isBlank(UserInfo.getFirstName())
      ? UserInfo.getLastName()
      : UserInfo.getFirstName();
    return new List<Response>{ response };
  }
}
