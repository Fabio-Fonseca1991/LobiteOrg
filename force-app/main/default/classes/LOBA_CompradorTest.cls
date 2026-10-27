/**
 * Tests for LOBA_Comprador: the establishment's won deals, with no date window and never the group's.
 */
@IsTest
private class LOBA_CompradorTest {
  @TestSetup
  static void setup() {
    Map<String, PricebookEntry> entries = LOBA_TestDataPropostas.createCatalogue();
    LOBA_TestDataPropostas.createRuralProject(entries);
    LOBA_TestDataPropostas.createClientReplacement(entries);
  }

  @IsTest
  static void shouldGiveFirstAndLastWonDeal_WhenClientHasWonDeals() {
    Id accountId = accountIdOf(LOBA_TestDataPropostas.ACCOUNT_CLIENTE);

    LOBA_Comprador buyer = LOBA_Comprador.of(accountId);

    Assert.isTrue(buyer.temGanha, 'Has won deals');
    Assert.areEqual(
      LOBA_TestDataPropostas.CLIENTE_FIRST_WON,
      buyer.primeiraGanha,
      'First won, 2021, no window'
    );
    Assert.areEqual(
      Date.today().addDays(-LOBA_TestDataPropostas.CLIENTE_LAST_WON_DAYS_AGO),
      buyer.ultimaGanha,
      'Last won'
    );
    Assert.areEqual(
      'COMPRADOR cliente desde 15/06/2021 · última compra ganha ' +
      LOBA_OpportunityContextFormatter.formatDate(buyer.ultimaGanha),
      buyer.texto(),
      'Line'
    );
  }

  @IsTest
  static void shouldBeNew_WhenNoWonDeal() {
    Id accountId = accountIdOf(LOBA_TestDataPropostas.ACCOUNT_RURAL);

    LOBA_Comprador buyer = LOBA_Comprador.of(accountId);

    Assert.isFalse(buyer.temGanha, 'Lost deals only');
    Assert.isNull(buyer.primeiraGanha, 'No first won');
    Assert.areEqual(
      'COMPRADOR sem compras ganhas neste estabelecimento (cliente novo)',
      buyer.texto(),
      'Line'
    );
  }

  @IsTest
  static void shouldIgnoreTheGroup_WhenEstablishmentHasNoWonDeal() {
    Account parentGroup = LOBA_TestDataFactory.newEntity('Grupo Proposta');
    insert parentGroup;
    Account site = [
      SELECT Id
      FROM Account
      WHERE Name = :LOBA_TestDataPropostas.ACCOUNT_RURAL
    ];
    site.ParentId = parentGroup.Id;
    update site;
    insert LOBA_TestDataFactory.newOpportunity(
      'Compra do grupo',
      parentGroup.Id,
      LOBA_TestDataFactory.RT_REPLACEMENT,
      'Ganha',
      Date.newInstance(2020, 1, 10)
    );

    LOBA_Comprador buyer = LOBA_Comprador.of(site.Id);

    Assert.isFalse(
      buyer.temGanha,
      'The group buys, the establishment is still new'
    );
  }

  private static Id accountIdOf(String name) {
    return [SELECT Id FROM Account WHERE Name = :name].Id;
  }
}
