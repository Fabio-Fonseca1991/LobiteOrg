/**
 * Shared set-up and calls for the tests of LOBA_PR_AtivosNegocio and its helpers. An empty org keeps no asset on a deal
 * line, so the tests build the settings by hand (LOBA_PR_AtivosNegocioLeitura.Config) and let the line's product stand in
 * for the line's asset: the reading, the matching and the sentences run on real records, only the lookup to Asset is
 * missing. The real lookup is tested in LOBA_Fixture_AtivosTest, in a scratch org that has the fixture field.
 */
@IsTest
public class LOBA_PR_AtivosNegocioTestHelp {
  public static final String DEAL = 'Negocio Ativos Alfa';
  public static final String PRODUCT_A = 'Produto Ativos A';
  public static final String PRODUCT_B = 'Produto Ativos B';

  /** Builds the records the tests share: a deal with two lines and three assets (two of the first product). */
  public static void setup() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Ativos Teste');
    Opportunity deal = LOBA_PR_TestData.createDeal(client.Id, DEAL);
    PricebookEntry entryA = LOBA_PR_TestData.createProduct(PRODUCT_A, 100);
    PricebookEntry entryB = LOBA_PR_TestData.createProduct(PRODUCT_B, 250);
    update new Product2(
      Id = entryA.Product2Id,
      ProductCode = 'PA-1',
      Description = 'Em stock'
    );
    insert new List<OpportunityLineItem>{
      new OpportunityLineItem(
        OpportunityId = deal.Id,
        PricebookEntryId = entryA.Id,
        Quantity = 2,
        UnitPrice = 100
      ),
      new OpportunityLineItem(
        OpportunityId = deal.Id,
        PricebookEntryId = entryB.Id,
        Quantity = 1,
        UnitPrice = 250
      )
    };
    insert new List<Asset>{
      new Asset(
        Name = 'AB-12',
        SerialNumber = 'SN-111',
        AccountId = client.Id,
        Product2Id = entryA.Product2Id,
        Description = 'Reservado'
      ),
      new Asset(
        Name = 'CD-34',
        SerialNumber = 'SN-222',
        AccountId = client.Id,
        Product2Id = entryA.Product2Id
      ),
      new Asset(
        Name = 'EF-56',
        SerialNumber = 'SN-333',
        AccountId = client.Id,
        Product2Id = entryB.Product2Id
      )
    };
  }

  /**
   * Settings built by hand: the line's «asset» is its product, the state is the Description text and the extra field is the
   * product's code.
   * @return The settings
   */
  public static LOBA_PR_AtivosNegocioLeitura.Config config() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.ASSET_EXTRA_FIELDS,
      'ProductCode'
    );
    LOBA_PR_AtivosNegocioLeitura.Config config = new LOBA_PR_AtivosNegocioLeitura.Config();
    config.campo = 'Product2Id';
    config.relacao = 'Product2';
    config.editavel = true;
    config.estado = Product2.Description.getDescribe();
    config.extras = LOBA_AC_CamposExtra.resolve(
      'Product2',
      LOBA_AC_Config.ASSET_EXTRA_FIELDS
    );
    return config;
  }

  /**
   * A deal by name.
   * @param name The deal's name
   * @return The deal
   */
  public static Opportunity deal(String name) {
    return [
      SELECT Id, Name, StageName, IsClosed, OwnerId, SystemModstamp
      FROM Opportunity
      WHERE Name = :name
      LIMIT 1
    ];
  }

  /**
   * A request.
   * @param modo «ver», «rever» or «gravar»
   * @param oportunidade The deal's name or Id
   * @param linha The line in words
   * @param ativo The asset in words
   * @return The request
   */
  public static LOBA_PR_AtivosNegocio.Request request(
    String modo,
    String oportunidade,
    String linha,
    String ativo
  ) {
    LOBA_PR_AtivosNegocio.Request request = new LOBA_PR_AtivosNegocio.Request();
    request.modo = modo;
    request.oportunidade = oportunidade;
    request.linha = linha;
    request.ativo = ativo;
    return request;
  }

  /**
   * One request through the action's own path, with the settings given.
   * @param request The request
   * @param config The settings; null for an org that keeps no assets on its lines
   * @return The response
   */
  public static LOBA_PR_AtivosNegocio.Response run(
    LOBA_PR_AtivosNegocio.Request request,
    LOBA_PR_AtivosNegocioLeitura.Config config
  ) {
    return LOBA_PR_AtivosNegocio.run(request, config);
  }

  /**
   * One request through the invocable method, the way the agent calls it.
   * @param request The request
   * @return The response
   */
  public static LOBA_PR_AtivosNegocio.Response invoke(
    LOBA_PR_AtivosNegocio.Request request
  ) {
    return LOBA_PR_AtivosNegocio.ativos(
        new List<LOBA_PR_AtivosNegocio.Request>{ request }
      )
      .get(0);
  }
}
