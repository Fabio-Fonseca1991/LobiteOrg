/**
 * Tests of LOBA_PR_AlterarProposta, the save («gravar»), when the token asks for something the proposal can no longer take
 * or the org refuses: a token that names a line that is gone, a product outside the price book, a change that would leave
 * no lines, a broken payload, a field that is gone, a value the org refuses. In every case nothing is left written. The
 * save that works is tested in LOBA_PR_AlterarPropostaGravarTest. Standard objects only.
 */
@IsTest
private class LOBA_PR_AlterarPropostaGravarRecusaTest {
  private static final String NORTE = LOBA_PR_AlterarPropostaTestHelp.NORTE;
  private static final String SUL = LOBA_PR_AlterarPropostaTestHelp.SUL;
  private static final String BETA = LOBA_PR_AlterarPropostaTestHelp.BETA;
  private static final String GAMA = LOBA_PR_AlterarPropostaTestHelp.GAMA;

  @TestSetup
  static void makeData() {
    LOBA_PR_AlterarPropostaTestHelp.setup();
  }

  private static Map<String, QuoteLineItem> lines() {
    return LOBA_PR_AlterarPropostaTestHelp.lines(
      LOBA_PR_AlterarPropostaTestHelp.quote().Id
    );
  }

  private static void assertUntouched() {
    Map<String, QuoteLineItem> now = lines();
    Assert.areEqual(3, now.size());
    Assert.areEqual(3, now.get(NORTE).Quantity);
    Assert.areEqual(2, now.get(SUL).Quantity);
    Assert.areEqual(1, now.get(BETA).Quantity);
    Assert.areEqual(
      LOBA_PR_AlterarPropostaTestHelp.TOTAL,
      LOBA_PR_AlterarPropostaTestHelp.quote().TotalPrice
    );
  }

  @IsTest
  static void shouldNotSave_WhenTheProductIsNotInThePriceBookOfTheProposal() {
    Pricebook2 other = new Pricebook2(Name = 'Outra lista', IsActive = true);
    insert other;
    PricebookEntry foreign = new PricebookEntry(
      Pricebook2Id = other.Id,
      Product2Id = [SELECT Id FROM Product2 WHERE Name = :GAMA]
      .Id,
      UnitPrice = 1,
      IsActive = true
    );
    insert foreign;

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      LOBA_PR_AlterarPropostaTestHelp.tokenOf(
        new Map<String, Object>{
          LOBA_PR_AlterarPropostaGravar.KEY_LINES => new List<Object>{
            new Map<String, Object>{
              'e' => String.valueOf(foreign.Id),
              'q' => 1,
              'd' => null
            }
          }
        }
      )
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_LinhasPedido_EntradaForaDaLista,
        new List<String>{ GAMA }
      ),
      response.erro
    );
    assertUntouched();
  }

  @IsTest
  static void shouldNotSave_WhenTheChangeWouldLeaveNoLines() {
    Map<String, QuoteLineItem> now = lines();
    List<Object> all = new List<Object>();
    for (QuoteLineItem line : now.values()) {
      all.add(String.valueOf(line.Id));
    }

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      LOBA_PR_AlterarPropostaTestHelp.tokenOf(
        new Map<String, Object>{
          LOBA_PR_AlterarPropostaGravar.KEY_DELETE => all
        }
      )
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AlterarProposta_TirarTudo,
        new List<String>{ LOBA_PR_AlterarPropostaTestHelp.quote().QuoteNumber }
      ),
      response.erro
    );
    assertUntouched();
  }

  @IsTest
  static void shouldNotSave_WhenThePayloadIsBroken() {
    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      LOBA_PR_AlterarPropostaTestHelp.tokenOf(
        new Map<String, Object>{
          LOBA_PR_AlterarPropostaGravar.KEY_UPDATE => new List<Object>{
            new Map<String, Object>{ 'i' => 'nao-e-um-id' }
          }
        }
      )
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_BROKEN, response.erro);
  }

  @IsTest
  static void shouldNotSave_WhenAFieldIsGoneOrTheDiscountFieldIsNotUsable() {
    LOBA_PR_AlterarProposta.Response gone = LOBA_PR_AlterarPropostaTestHelp.save(
      LOBA_PR_AlterarPropostaTestHelp.tokenOf(
        new Map<String, Object>{
          LOBA_PR_AlterarPropostaGravar.KEY_FIELDS => new Map<String, Object>{
            'Campo_Que_Ja_Nao_Existe__c' => 'x'
          }
        }
      )
    );
    LOBA_PR_AlterarProposta.Response notUsable = LOBA_PR_AlterarPropostaTestHelp.save(
      LOBA_PR_AlterarPropostaTestHelp.tokenOf(
        new Map<String, Object>{
          LOBA_PR_AlterarPropostaGravar.KEY_DISCOUNT => '5',
          LOBA_PR_AlterarPropostaGravar.KEY_DISCOUNT_FIELD => 'QuoteNumber'
        }
      )
    );

    Assert.isFalse(gone.sucesso);
    Assert.isNotNull(gone.erro);
    Assert.isFalse(notUsable.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_CriarProposta_CampoDescontoInvalido,
        new List<String>{ 'QuoteNumber' }
      ),
      notUsable.erro
    );
    assertUntouched();
  }

  @IsTest
  static void shouldLeaveNothingWritten_WhenTheOrgRefusesAValue() {
    Map<String, QuoteLineItem> now = lines();
    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      LOBA_PR_AlterarPropostaTestHelp.tokenOf(
        new Map<String, Object>{
          LOBA_PR_AlterarPropostaGravar.KEY_DELETE => new List<Object>{
            String.valueOf(now.get(BETA).Id)
          },
          LOBA_PR_AlterarPropostaGravar.KEY_UPDATE => new List<Object>{
            new Map<String, Object>{
              'i' => String.valueOf(now.get(SUL).Id),
              'q' => '9',
              'd' => '150'
            }
          }
        }
      )
    );

    Assert.isFalse(response.sucesso);
    Assert.isNotNull(response.erro);
    Assert.isNull(response.registos);
    assertUntouched();
  }

  @IsTest
  static void shouldNotSave_WhenTheProposalIsGoneOrOutOfReach() {
    Quote gone = LOBA_PR_TestData.createQuote(
      LOBA_PR_AlterarPropostaTestHelp.quote().OpportunityId,
      'Proposta que desaparece'
    );
    delete gone;
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.ALTERAR,
      gone.Id,
      null,
      new Map<String, Object>()
    );

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      token
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_CHANGED, response.erro);
    assertUntouched();
  }
}
