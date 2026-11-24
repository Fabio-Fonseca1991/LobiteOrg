/**
 * Test fixture, never packaged. Renders a Visualforce page into a QuoteDocument from an invocable method, the way the
 * product's PDF action will, to observe what the platform allows (docs/produto/propostas-escrita.md).
 */
public with sharing class LOBA_Fixture_PdfGerar {
  /** One request: the Quote to render. */
  public class Pedido {
    @InvocableVariable(required=true)
    public Id propostaId;
  }

  /** What happened: the new QuoteDocument, or the exception's type and message. */
  public class Resposta {
    @InvocableVariable
    public Id documentoId;
    @InvocableVariable
    public Integer tamanho;
    @InvocableVariable
    public String erro;
  }

  /**
   * Renders the fixture page of each Quote and inserts it as a QuoteDocument. Never throws: a failure comes back in erro
   * as «Type: message», so the caller can read exactly what the platform said.
   * @param pedidos The Quotes to render.
   * @return One answer per request.
   */
  @InvocableMethod(
    label='LOBA Fixture Gerar PDF'
    description='Test fixture: renders a page into a QuoteDocument'
  )
  public static List<Resposta> gerar(List<Pedido> pedidos) {
    List<Resposta> out = new List<Resposta>();
    for (Pedido p : pedidos) {
      Resposta r = new Resposta();
      try {
        PageReference pagina = Page.LOBA_Fixture_QuotePdf;
        pagina.getParameters().put('id', p.propostaId);
        Blob pdf = pagina.getContentAsPDF();
        r.tamanho = pdf.size();
        QuoteDocument doc = new QuoteDocument(
          QuoteId = p.propostaId,
          Document = pdf
        );
        insert as user doc;
        r.documentoId = doc.Id;
      } catch (Exception e) {
        r.erro = e.getTypeName() + ': ' + e.getMessage();
      }
      out.add(r);
    }
    return out;
  }
}
