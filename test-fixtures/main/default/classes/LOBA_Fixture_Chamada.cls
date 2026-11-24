/**
 * Test fixture, never packaged. One invocable that runs an observation (LOBA_Fixture_Observador, LOBA_Fixture_PdfGerar)
 * as the calling user inside a normal request, not anonymous Apex, so what the platform answers can be seen the way an
 * agent action or a Flow would meet it (called through /actions/custom/apex/LOBA_Fixture_Chamada).
 */
public with sharing class LOBA_Fixture_Chamada {
  /** What to observe. */
  public class Pedido {
    @InvocableVariable(required=true)
    public String tipo;
    @InvocableVariable
    public Id registoId;
    @InvocableVariable
    public Id apoioId;
    @InvocableVariable
    public String modo;
    @InvocableVariable
    public String valor;
  }

  /** What the platform answered, as text. */
  public class Resposta {
    @InvocableVariable
    public String texto;
  }

  /**
   * Runs each observation.
   * @param pedidos The observations: tipo is escrever-bloqueado, inserir-bloqueado, ler-bloqueado, nome, pdf, pdf-depois-de-dml.
   * @return One text per request.
   */
  @InvocableMethod(
    label='LOBA Fixture Chamada'
    description='Test fixture: observation as the calling user'
  )
  public static List<Resposta> correr(List<Pedido> pedidos) {
    List<Resposta> out = new List<Resposta>();
    for (Pedido p : pedidos) {
      Resposta r = new Resposta();
      r.texto = UserInfo.getUserName() + ' | ' + observar(p);
      out.add(r);
    }
    return out;
  }

  private static String observar(Pedido p) {
    if (p.tipo == 'escrever-bloqueado') {
      return LOBA_Fixture_Observador.writeBlocked(p.registoId, null, p.modo);
    }
    if (p.tipo == 'inserir-bloqueado') {
      return LOBA_Fixture_Observador.writeBlocked(null, p.apoioId, p.modo);
    }
    if (p.tipo == 'ler-bloqueado') {
      return LOBA_Fixture_Observador.readBlocked(p.registoId);
    }
    if (p.tipo == 'nome') {
      return LOBA_Fixture_Observador.updateQuote(
        new Quote(Id = p.registoId, Name = p.valor),
        p.modo
      );
    }
    return pdf(p);
  }

  private static String pdf(Pedido p) {
    if (p.tipo == 'pdf-depois-de-dml') {
      update new Quote(Id = p.registoId, Description = 'dml antes do pdf');
    }
    LOBA_Fixture_PdfGerar.Pedido pedido = new LOBA_Fixture_PdfGerar.Pedido();
    pedido.propostaId = p.registoId;
    LOBA_Fixture_PdfGerar.Resposta r = LOBA_Fixture_PdfGerar.gerar(
      new List<LOBA_Fixture_PdfGerar.Pedido>{ pedido }
    )[0];
    return r.erro != null
      ? 'ERRO ' + r.erro
      : 'OK QuoteDocument=' + r.documentoId + ' bytes=' + r.tamanho;
  }
}
