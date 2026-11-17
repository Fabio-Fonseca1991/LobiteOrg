/**
 * Tests for the rep's words in "LOBA Criar tarefa" (LOBA_AC_CriarTarefaPalavras): kind, channel, subject and contact
 * names. Pure text rules, no records.
 */
@IsTest
private class LOBA_AC_CriarTarefaPalavrasTest {
  @IsTest
  static void shouldReadTheKindAndTheChannel_FromTheRepsWords() {
    Assert.areEqual(
      'reuniao',
      LOBA_AC_CriarTarefaPalavras.kindOf('Reunião'),
      'Meeting'
    );
    Assert.areEqual(
      'reuniao',
      LOBA_AC_CriarTarefaPalavras.kindOf('visita'),
      'Visit'
    );
    Assert.areEqual(
      'registo',
      LOBA_AC_CriarTarefaPalavras.kindOf('liguei'),
      'Something done'
    );
    Assert.areEqual(
      'tarefa',
      LOBA_AC_CriarTarefaPalavras.kindOf('tarefa'),
      'Task'
    );
    Assert.areEqual(
      'WhatsApp',
      LOBA_AC_CriarTarefaPalavras.channelOf('por WhatsApp'),
      'WhatsApp'
    );
    Assert.areEqual(
      'Telefone',
      LOBA_AC_CriarTarefaPalavras.channelOf('ligar'),
      'Phone'
    );
    Assert.isNull(
      LOBA_AC_CriarTarefaPalavras.channelOf('amanhã'),
      'No channel'
    );
    Assert.areEqual(
      'tarefa',
      LOBA_AC_CriarTarefaPalavras.kindOf('Liga'),
      'The rep\'s imperative'
    );
    Assert.areEqual(
      'Telefone',
      LOBA_AC_CriarTarefaPalavras.channelOf('ligação'),
      'Phone'
    );
    Assert.areEqual(
      'registo',
      LOBA_AC_CriarTarefaPalavras.kindOf('liguei'),
      'Still something done'
    );
  }

  @IsTest
  static void shouldKeepAConcreteAction_AndDropARestatedOne() {
    Assert.isFalse(
      LOBA_AC_CriarTarefaPalavras.restatesTheAction(
        'enviar catálogo de fornos'
      ),
      'A concrete action stays'
    );
    Assert.isTrue(
      LOBA_AC_CriarTarefaPalavras.restatesTheAction('Ligação ao Rui Matos'),
      'Only the action again'
    );
  }

  @IsTest
  static void shouldWriteTheSubject_FromTheKindChannelAndContact() {
    Assert.areEqual(
      'Ligar a Rui Matos · Hotel Teste',
      LOBA_AC_CriarTarefaPalavras.subjectFor(
        LOBA_AC_PedidoRegisto.KIND_TASK,
        LOBA_AC_PedidoRegisto.CHANNEL_PHONE,
        null,
        'Rui Matos',
        'Hotel Teste'
      ),
      'A call task'
    );
    Assert.areEqual(
      'Visita · Hotel Teste',
      LOBA_AC_CriarTarefaPalavras.subjectFor(
        LOBA_AC_PedidoRegisto.KIND_MEETING,
        LOBA_AC_PedidoRegisto.CHANNEL_IN_PERSON,
        null,
        'Rui Matos',
        'Hotel Teste'
      ),
      'A visit names the place'
    );
    Assert.areEqual(
      'Enviar o catálogo · Hotel Teste',
      LOBA_AC_CriarTarefaPalavras.subjectFor(
        LOBA_AC_PedidoRegisto.KIND_TASK,
        null,
        'enviar o catálogo',
        'Rui Matos',
        'Hotel Teste'
      ),
      'The rep\'s own action'
    );
  }

  @IsTest
  static void shouldMatchAName_ByTheStartOfItsWords() {
    Assert.isTrue(
      LOBA_AC_CriarTarefaPalavras.matchesName('rui matos', 'rui'),
      'First name'
    );
    Assert.isTrue(
      LOBA_AC_CriarTarefaPalavras.matchesName('nuno valente', 'n valente'),
      'Initial and surname'
    );
    Assert.isFalse(
      LOBA_AC_CriarTarefaPalavras.matchesName('rui matos', 'joaquim'),
      'Another person'
    );
  }
}
