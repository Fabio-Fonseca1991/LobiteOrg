/**
 * LOBA_Capacidades: the names in their fixed order, everything on without records, one switch off at a time, and the
 * refusal sentence of each capability.
 */
@IsTest
private class LOBA_CapacidadesTest {
  private static final List<String> ALL = new List<String>{
    'Necessidades',
    'Produtos',
    'Descontos',
    'Ofertas',
    'Plano_Pagamento',
    'Conta_Corrente',
    'Aprovacao',
    'Pdf',
    'Resumo_Reunioes',
    'Fase_Oportunidade'
  };

  @IsTest
  static void withoutRecordsEveryCapabilityIsOnInTheDocumentedOrder() {
    Assert.areEqual(ALL, LOBA_Capacidades.names());
    Assert.areEqual(String.join(ALL, ';'), LOBA_Capacidades.active());
    for (String name : ALL) {
      Assert.isTrue(LOBA_Capacidades.isOn(name), name);
      Assert.isNull(LOBA_Capacidades.refusal(name), name);
    }
  }

  @IsTest
  static void aSwitchedOffCapabilityLeavesTheListAndKeepsTheOrderOfTheRest() {
    LOBA_Config.setSwitch(LOBA_Capacidades.GIFTS, false);
    LOBA_Config.setSwitch(LOBA_Capacidades.PDF, false);

    Assert.areEqual(
      'Necessidades;Produtos;Descontos;Plano_Pagamento;Conta_Corrente;Aprovacao;Resumo_Reunioes;Fase_Oportunidade',
      LOBA_Capacidades.active()
    );
    Assert.isFalse(LOBA_Capacidades.isOn(LOBA_Capacidades.GIFTS));
    Assert.isTrue(LOBA_Capacidades.isOn(LOBA_Capacidades.NEEDS));
  }

  @IsTest
  static void everythingOffGivesAnEmptyText() {
    for (String name : ALL) {
      LOBA_Config.setSwitch(name, false);
    }

    Assert.areEqual('', LOBA_Capacidades.active());
  }

  @IsTest
  static void theRefusalNamesWhatTheOrganisationDoesNotUse() {
    Map<String, String> expected = new Map<String, String>{
      'Necessidades' => 'Esta organização não usa a validação das necessidades.',
      'Produtos' => 'Esta organização não usa a proposta de produtos.',
      'Descontos' => 'Esta organização não usa regras de desconto.',
      'Ofertas' => 'Esta organização não usa ofertas.',
      'Plano_Pagamento' => 'Esta organização não usa planos de pagamento nas propostas.',
      'Conta_Corrente' => 'Esta organização não usa a conta corrente.',
      'Aprovacao' => 'Esta organização não usa a aprovação de propostas.',
      'Pdf' => 'Esta organização não usa o PDF da proposta.',
      'Resumo_Reunioes' => 'Esta organização não usa o resumo das reuniões.',
      'Fase_Oportunidade' => 'Esta organização não acompanha a fase da oportunidade pela proposta.'
    };
    Assert.areEqual(new Set<String>(ALL), expected.keySet());
    for (String name : ALL) {
      LOBA_Config.setSwitch(name, false);
      Assert.areEqual(expected.get(name), LOBA_Capacidades.refusal(name), name);
    }
  }

  @IsTest
  static void aNameIsKnownWhateverItsCaseAndAnUnknownOneIsNot() {
    Assert.isTrue(LOBA_Capacidades.isKnown('contA_corrente'));
    Assert.isFalse(LOBA_Capacidades.isKnown('Nao_Existe'));
    Assert.isFalse(LOBA_Capacidades.isKnown(null));
  }

  @IsTest
  static void aNameThatIsNotACapabilityIsNeverRefused() {
    LOBA_Config.setSwitch('Nao_Existe', false);

    Assert.isNull(LOBA_Capacidades.refusal('Nao_Existe'));
  }

  @IsTest
  static void theAgenteComercialsCapabilityIsKnownAndOnButNotInTheQuotationManagersList() {
    Assert.isTrue(LOBA_Capacidades.isKnown('apagar_atividade'));
    Assert.isTrue(LOBA_Capacidades.isOn(LOBA_Capacidades.DELETE_ACTIVITY));
    Assert.isNull(LOBA_Capacidades.refusal(LOBA_Capacidades.DELETE_ACTIVITY));
    Assert.isFalse(
      LOBA_Capacidades.names().contains(LOBA_Capacidades.DELETE_ACTIVITY)
    );
    Assert.isFalse(
      LOBA_Capacidades.active().contains(LOBA_Capacidades.DELETE_ACTIVITY)
    );

    LOBA_Config.setSwitch(LOBA_Capacidades.DELETE_ACTIVITY, false);

    Assert.isFalse(LOBA_Capacidades.isOn(LOBA_Capacidades.DELETE_ACTIVITY));
    Assert.areEqual(
      'Esta organização não permite apagar tarefas e reuniões pelo agente.',
      LOBA_Capacidades.refusal('APAGAR_ATIVIDADE')
    );
  }
}
