/**
 * Tests for LOBA_PR_Erros. The texts of a flow's error, a locked record, an approval and an inaccessible field are
 * fixtures (strings) taken from what the platform returned in the scratch org, since an empty org has no flow or
 * approval process to raise them; failures an empty org can produce (a missing required field, a too long value, a
 * field the user cannot edit, a query on a field that is not there, an approval with no process) are tested with the
 * real exception or result.
 */
@IsTest
private class LOBA_PR_ErrosTest {
  private static final String RULE_TEXT = 'A data de entrega tem de ser futura.';
  private static final String FLOW_TEXT =
    'We can\'t save this record because the “LOBA_Fixture_FlowFalha” process failed. Give your Salesforce admin ' +
    'these details. CANNOT_EXECUTE_FLOW_TRIGGER: This error occurred when the flow tried to create records: ' +
    'REQUIRED_FIELD_MISSING: Required fields are missing: [Name]. You can look up ExceptionCode values in the ' +
    '<a href=\'https://developer.salesforce.com/docs/atlas.en-us.api.meta/api/sforce_api_calls_concepts_core_data_objects.htm#\'>' +
    'SOAP API Developer Guide</a>.';
  private static final String INACCESSIBLE_TEXT =
    'Operation failed due to fields being inaccessible on Sobject Quote, check errors on Exception or Result!  ' +
    'fieldNames: LOBA_Fixture_Bloqueado__c';

  // ---- the platform's texts, as fixtures ------------------------------------------------------------------

  @IsTest
  static void shouldKeepTheClientsOwnValidationSentence() {
    Assert.areEqual(
      RULE_TEXT,
      LOBA_PR_Erros.fromText(
        'FIELD_CUSTOM_VALIDATION_EXCEPTION',
        RULE_TEXT,
        new List<String>()
      ),
      'Page level rule'
    );
    Assert.areEqual(
      RULE_TEXT,
      LOBA_PR_Erros.fromException(
        new TypeException(
          'Update failed. First exception on row 0 with id 0Q0000000000001AAA; first error: ' +
            'FIELD_CUSTOM_VALIDATION_EXCEPTION, ' +
            RULE_TEXT +
            ': [Description]'
        )
      ),
      'Field level rule, trailing field list cut from the wrapped message'
    );
  }

  @IsTest
  static void shouldNeverAlterTheClientsOwnSentenceOnceTheParseIsDone() {
    // getDmlMessage and Database.Error.getMessage carry the client's text alone: «<», «>» and a final list are theirs.
    for (
      String text : new List<String>{
        'O desconto tem de ser <5 % ou >10 %.',
        'Preço fora do intervalo: [10-20]',
        'Escolhe <b>um</b> valor. No such column x',
        'Access to entity \'Quote\' denied pela política da empresa.'
      }
    ) {
      Assert.areEqual(
        text,
        LOBA_PR_Erros.fromText(
          'FIELD_CUSTOM_VALIDATION_EXCEPTION',
          text,
          new List<String>()
        ),
        'Untouched: ' + text
      );
    }
  }

  @IsTest
  static void shouldSaySomethingForAnEmptyRuleTextAndANullMessage() {
    Assert.areEqual(
      LOBA_PR_Erros.GENERIC,
      LOBA_PR_Erros.fromText('FIELD_CUSTOM_VALIDATION_EXCEPTION', '  ', null),
      'Blank rule text'
    );
    Assert.isFalse(
      String.isBlank(LOBA_PR_Erros.fromException(new CalloutException())),
      'An exception without a message still says something'
    );
    Assert.areEqual(
      'Não foi possível concluir: sem código',
      LOBA_PR_Erros.fromText('', 'sem código', null),
      'No status code'
    );
  }

  @IsTest
  static void shouldNameTheRequiredFieldOfAWrappedExceptionFromItsTrailingList() {
    Exception wrapped = new TypeException(
      'Insert failed. First exception on row 0; first error: REQUIRED_FIELD_MISSING, Required fields are missing: [Name]: [Name]'
    );

    Assert.areEqual(
      'Falta um campo obrigatório: Name.',
      LOBA_PR_Erros.fromException(wrapped),
      'Wrapped'
    );
  }

  @IsTest
  static void shouldJoinTheMessagesOfSeveralFailedRowsOnce() {
    try {
      insert as user new List<Account>{
        new Account(),
        new Account(Name = 'x'.repeat(300)),
        new Account()
      };
      Assert.fail('Neither row may insert');
    } catch (DmlException e) {
      Assert.areEqual(
        'Falta um campo obrigatório: Name. O valor do campo Name é demasiado comprido.',
        LOBA_PR_Erros.fromException(e),
        'One sentence per kind of failure'
      );
    }
  }

  @IsTest
  static void shouldMapTheStatusCodeWhateverLanguageTheTextIsIn() {
    Assert.areEqual(
      LOBA_PR_Erros.LOCKED,
      LOBA_PR_Erros.fromText(
        'ENTITY_IS_LOCKED',
        'Este registo está bloqueado. Contacte o administrador.',
        null
      ),
      'Portuguese text of a locked record'
    );
    Assert.areEqual(
      LOBA_PR_Erros.ROW_LOCK,
      LOBA_PR_Erros.fromText(
        'unable_to_lock_row',
        'não foi possível obter acesso exclusivo',
        null
      ),
      'A status code in lower case'
    );
  }

  @IsTest
  static void shouldNameAnUnhandledFlowFaultWhenTheStatusCodeCameWrappedOnly() {
    Exception wrapped = new TypeException(
      'Update failed. First exception on row 0 with id 0Q0000000000001AAA; first error: ' +
        'CANNOT_EXECUTE_FLOW_TRIGGER, We can\'t save this record because the “Flow_X” process failed. ' +
        'Give your Salesforce admin these details. This error occurred when the flow tried to update records: ' +
        'FIELD_CUSTOM_VALIDATION_EXCEPTION: Texto do cliente. You can look up ExceptionCode values in the ' +
        '<a href=\'https://x.y\'>SOAP API Developer Guide</a>.: []'
    );

    String message = LOBA_PR_Erros.fromException(wrapped);

    Assert.isTrue(message.contains('Flow_X'), 'Names the flow: ' + message);
    Assert.isTrue(
      message.contains('Texto do cliente'),
      'Keeps the cause: ' + message
    );
    Assert.isFalse(message.contains('<a'), 'No link: ' + message);
    Assert.isFalse(message.contains('SOAP'), 'No pointer: ' + message);
    Assert.isFalse(message.contains(': []'), 'No list: ' + message);
  }

  @IsTest
  static void shouldUnwrapADmlMessageBuiltByThePlatform() {
    Exception wrapped = new TypeException(
      'Update failed. First exception on row 0 with id 0Q0000000000001AAA; first error: ' +
        'FIELD_CUSTOM_VALIDATION_EXCEPTION, ' +
        RULE_TEXT +
        ': []'
    );

    Assert.areEqual(
      RULE_TEXT,
      LOBA_PR_Erros.fromException(wrapped),
      'Rule text without the wrapping'
    );
  }

  @IsTest
  static void shouldUnwrapAFlowsCustomErrorLikeAValidationRule() {
    Exception wrapped = new TypeException(
      'Update failed. First exception on row 0 with id 0Q0000000000001AAA; first error: ' +
      'FIELD_CUSTOM_VALIDATION_EXCEPTION, O desconto excede o limite da tua equipa.: []'
    );

    Assert.areEqual(
      'O desconto excede o limite da tua equipa.',
      LOBA_PR_Erros.fromException(wrapped),
      'Flow text as written'
    );
  }

  @IsTest
  static void shouldNameTheFlowAndDropTheLinkOfAnUnhandledFlowFault() {
    String message = LOBA_PR_Erros.fromText(
      'REQUIRED_FIELD_MISSING',
      FLOW_TEXT,
      new List<String>()
    );

    Assert.isTrue(
      message.contains('LOBA_Fixture_FlowFalha'),
      'Names the flow: ' + message
    );
    Assert.isTrue(
      message.contains('Required fields are missing: [Name]'),
      'Keeps the cause: ' + message
    );
    Assert.isFalse(message.contains('<a'), 'No HTML: ' + message);
    Assert.isFalse(
      message.contains('SOAP API'),
      'No documentation pointer: ' + message
    );
    Assert.isFalse(
      message.contains('Falta um campo obrigatório'),
      'Not read as a plain missing field'
    );
  }

  @IsTest
  static void shouldUnwrapAFlowFaultFromTheWholeExceptionMessage() {
    Exception wrapped = new TypeException(
      'Update failed. First exception on row 0 with id 0Q0000000000001AAA; first error: REQUIRED_FIELD_MISSING, ' +
        FLOW_TEXT +
        ': []'
    );

    String message = LOBA_PR_Erros.fromException(wrapped);

    Assert.isTrue(
      message.contains('LOBA_Fixture_FlowFalha'),
      'Names the flow: ' + message
    );
    Assert.isFalse(
      message.contains('Update failed'),
      'No platform wrapping: ' + message
    );
    Assert.isFalse(message.endsWith(': []'), 'No trailing list: ' + message);
  }

  @IsTest
  static void shouldSayThatTheRecordIsLocked() {
    String message = LOBA_PR_Erros.fromText(
      'ENTITY_IS_LOCKED',
      'This record is locked. If you need to edit it, contact your admin.',
      new List<String>()
    );

    Assert.isTrue(message.contains('bloqueado'), 'Locked: ' + message);
    Assert.isTrue(message.contains('aprovação'), 'Approval: ' + message);
  }

  @IsTest
  static void shouldMapTheApprovalCodes() {
    String none = LOBA_PR_Erros.fromText(
      'NO_APPLICABLE_PROCESS',
      'No applicable approval process was found.',
      null
    );
    String already = LOBA_PR_Erros.fromText(
      'ALREADY_IN_PROCESS',
      'This record is currently in an approval process. A record can be in only one approval process at a time.',
      null
    );
    String noAccess = LOBA_PR_Erros.fromText(
      'INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY',
      'insufficient access rights on cross-reference id',
      null
    );
    String gone = LOBA_PR_Erros.fromText(
      'INVALID_CROSS_REFERENCE_KEY',
      'invalid cross reference id',
      null
    );

    Assert.isTrue(
      none.contains('processo de aprovação'),
      'No process: ' + none
    );
    Assert.isTrue(
      already.contains('já está em aprovação'),
      'Already: ' + already
    );
    Assert.areEqual('Não tens acesso a este registo.', noAccess, 'No access');
    Assert.isTrue(gone.contains('já não existe'), 'Gone: ' + gone);
  }

  @IsTest
  static void shouldNameTheRequiredFieldFromTheFieldListOrTheText() {
    String fromFields = LOBA_PR_Erros.fromText(
      'REQUIRED_FIELD_MISSING',
      'missing required field: [nextApproverIds]',
      new List<String>{ 'nextApproverIds' }
    );
    String fromText = LOBA_PR_Erros.fromText(
      'REQUIRED_FIELD_MISSING',
      'Required fields are missing: [OpportunityId]',
      new List<String>()
    );
    String nothing = LOBA_PR_Erros.fromText('REQUIRED_FIELD_MISSING', '', null);

    Assert.areEqual(
      'Falta um campo obrigatório: nextApproverIds.',
      fromFields,
      'From the field list'
    );
    Assert.areEqual(
      'Falta um campo obrigatório: OpportunityId.',
      fromText,
      'From the text'
    );
    Assert.areEqual('Falta um campo obrigatório.', nothing, 'Without a name');
  }

  @IsTest
  static void shouldSayThatTheUserHasNoAccessToAField() {
    String message = LOBA_PR_Erros.fromText(
      'CANNOT_INSERT_UPDATE_ACTIVATE_ENTITY',
      INACCESSIBLE_TEXT,
      new List<String>{ 'LOBA_Fixture_Bloqueado__c' }
    );
    String fromTextOnly = LOBA_PR_Erros.fromText(
      'CANNOT_INSERT_UPDATE_ACTIVATE_ENTITY',
      INACCESSIBLE_TEXT,
      new List<String>()
    );

    Assert.areEqual(
      'Não tens acesso ao campo LOBA_Fixture_Bloqueado__c.',
      message,
      'Names the field'
    );
    Assert.areEqual(
      message,
      fromTextOnly,
      'Field name found in the text when the list is empty'
    );
  }

  @IsTest
  static void shouldSayThatTheUserHasNoAccessToTheObject() {
    String message = LOBA_PR_Erros.fromText(
      'CANNOT_INSERT_UPDATE_ACTIVATE_ENTITY',
      'Access to entity \'Quote\' denied',
      null
    );

    Assert.areEqual(
      'Não tens acesso a este tipo de registo (Quote).',
      message,
      'Entity denied'
    );
  }

  @IsTest
  static void shouldMapASecurityExceptionAndAQueryOnAFieldNotThere() {
    String entity = LOBA_PR_Erros.fromException(
      new SecurityException('Access to entity \'Quote\' denied')
    );
    String column = LOBA_PR_Erros.fromException(
      new QueryException(
        'No such column \'LOBA_Fixture_Bloqueado__c\' on entity \'Quote\'. If you are attempting to use a custom field, be sure to append the \'__c\' after the custom field name.'
      )
    );

    Assert.areEqual(
      'Não tens acesso a este tipo de registo (Quote).',
      entity,
      'Security exception'
    );
    Assert.areEqual(
      'Não tens acesso ao campo LOBA_Fixture_Bloqueado__c, ou ele não existe.',
      column,
      'Query on a field not readable'
    );
  }

  @IsTest
  static void shouldMapTooLongAndRowLockAndTheGenericOne() {
    String tooLong = LOBA_PR_Erros.fromText(
      'STRING_TOO_LONG',
      'Description: data value too large: abc (max length=32000)',
      new List<String>{ 'Description' }
    );
    String locked = LOBA_PR_Erros.fromText(
      'UNABLE_TO_LOCK_ROW',
      'unable to obtain exclusive access to this record',
      null
    );
    String other = LOBA_PR_Erros.fromText(
      'FIELD_INTEGRITY_EXCEPTION',
      'Can\'t change quote owner. Enable quotes without parent opportunities.: Owner ID',
      new List<String>{ 'OwnerId' }
    );

    Assert.areEqual(
      'O valor do campo Description é demasiado comprido.',
      tooLong,
      'Too long'
    );
    Assert.isTrue(locked.contains('outra operação'), 'Row lock: ' + locked);
    Assert.isTrue(
      other.startsWith('Não foi possível concluir: '),
      'Generic: ' + other
    );
    Assert.isTrue(
      other.contains('Can\'t change quote owner'),
      'Still shows the platform text: ' + other
    );
  }

  @IsTest
  static void shouldHaveASafeSentenceWhenThereIsNothing() {
    Assert.areEqual(
      LOBA_PR_Erros.GENERIC,
      LOBA_PR_Erros.fromException(null),
      'No exception'
    );
    Assert.areEqual(
      LOBA_PR_Erros.GENERIC,
      LOBA_PR_Erros.fromText(null, null, null),
      'No text'
    );
    Assert.areEqual(
      'Não foi possível concluir: erro estranho',
      LOBA_PR_Erros.fromException(new CalloutException('erro estranho')),
      'Any other exception shows its text'
    );
  }

  @IsTest
  static void shouldJoinEachMessageOnce() {
    Assert.areEqual(
      'Primeira. Segunda.',
      LOBA_PR_Erros.join(
        new List<String>{ 'Primeira.', 'Segunda.', 'Primeira.', null, ' ' }
      ),
      'Distinct, in order'
    );
    Assert.areEqual(
      'Sem ponto. Com ponto.',
      LOBA_PR_Erros.join(new List<String>{ 'Sem ponto', 'Com ponto.' }),
      'A full stop where several are joined'
    );
    Assert.areEqual(
      'Sem ponto',
      LOBA_PR_Erros.join(new List<String>{ 'Sem ponto' }),
      'A single one stays as is'
    );
    Assert.isNull(LOBA_PR_Erros.join(new List<String>()), 'Nothing');
    Assert.isNull(LOBA_PR_Erros.join(null), 'Null');
  }

  // ---- real failures an empty org can produce -------------------------------------------------------------

  @IsTest
  static void shouldMapARealMissingRequiredFieldException() {
    try {
      insert as user new Account();
      Assert.fail('An account without a name must not insert');
    } catch (DmlException e) {
      String message = LOBA_PR_Erros.fromException(e);
      Assert.areEqual(
        'Falta um campo obrigatório: Name.',
        message,
        'Real exception'
      );
    }
  }

  @IsTest
  static void shouldMapARealTooLongValue() {
    try {
      insert as user new Account(Name = 'x'.repeat(300));
      Assert.fail('A name of 300 characters must not insert');
    } catch (DmlException e) {
      String message = LOBA_PR_Erros.fromException(e);
      Assert.areEqual(
        'O valor do campo Name é demasiado comprido.',
        message,
        'Real exception'
      );
    }
  }

  @IsTest
  static void shouldMapARealRefusalOfAFieldTheUserCannotEdit() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Campo');
    Contact person = LOBA_AC_TestData.newContact(
      client.Id,
      'Rita Campos',
      null
    );
    insert person;
    User rep = LOBA_PR_TestData.createRep();
    // A real refusal needs a rep whose profile does not edit the package's field, as where nothing installed the base
    // for all users (the base's own build, a source deploy, an install for admins only): those runs prove the mapping.
    // An install for all users gives every profile the field: there the refusal must not appear.
    Boolean profileEdits = LOBA_AC_TestPerfis.profileEdits(
      rep.ProfileId,
      'Contact.LOBA_Canal_Preferido__c'
    );
    String fieldRefusal = 'Não tens acesso ao campo LOBA_Canal_Preferido__c.';
    String message;
    System.runAs(rep) {
      try {
        person.LOBA_Canal_Preferido__c = 'Email';
        update as user person;
        Assert.isTrue(
          profileEdits,
          'A rep without the field permission cannot edit the preferred channel'
        );
      } catch (Exception e) {
        message = LOBA_PR_Erros.fromException(e);
      }
    }

    if (profileEdits) {
      Assert.areNotEqual(
        fieldRefusal,
        message,
        'His profile edits the field: no field refusal'
      );
    } else {
      Assert.areEqual(fieldRefusal, message, 'Real field refusal');
    }
  }

  @IsTest
  static void shouldMapARealSaveResultAndJoinSeveralErrors() {
    Database.SaveResult result = Database.insert(new Account(), false);
    List<Database.SaveResult> results = Database.insert(
      new List<Account>{ new Account(), new Account() },
      false
    );

    Assert.areEqual(
      'Falta um campo obrigatório: Name.',
      LOBA_PR_Erros.fromSave(result),
      'One result'
    );
    Assert.areEqual(
      'Falta um campo obrigatório: Name.',
      LOBA_PR_Erros.fromErrors(results[0].getErrors()),
      'Error list'
    );
    Assert.areEqual(
      'Falta um campo obrigatório: Name.',
      LOBA_PR_Erros.fromErrors(
        new List<Database.Error>{
          results[0].getErrors()[0],
          results[1].getErrors()[0]
        }
      ),
      'The same message of two rows once'
    );
    Assert.isNull(
      LOBA_PR_Erros.fromSave(Database.insert(new Account(Name = 'Boa'), false)),
      'Success'
    );
    Assert.isNull(LOBA_PR_Erros.fromSave(null), 'Null');
    Assert.isNull(LOBA_PR_Erros.fromErrors(null), 'No errors');
  }

  @IsTest
  static void shouldMapARealDeleteResult() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Apagar');
    delete client;
    Database.DeleteResult again = Database.delete(client.Id, false);
    Database.DeleteResult fine = Database.delete(
      LOBA_PR_TestData.createAccount('Cliente Ok').Id,
      false
    );

    Assert.isFalse(again.isSuccess(), 'Deleting twice fails');
    Assert.isNotNull(
      LOBA_PR_Erros.fromDelete(again),
      'A message for the failure'
    );
    Assert.isNull(LOBA_PR_Erros.fromDelete(fine), 'Success');
    Assert.isNull(LOBA_PR_Erros.fromDelete(null), 'Null');
  }

  @IsTest
  static void shouldMapARealApprovalWithNoProcess() {
    Opportunity deal = LOBA_PR_TestData.createDeal(
      LOBA_PR_TestData.createAccount('Cliente Aprov').Id,
      'Negócio Aprov'
    );
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Proposta Aprov');
    Approval.ProcessSubmitRequest request = new Approval.ProcessSubmitRequest();
    request.setObjectId(proposal.Id);

    Approval.ProcessResult result = Approval.process(request, false);

    Assert.isFalse(result.isSuccess(), 'No process in an empty org');
    Assert.isTrue(
      LOBA_PR_Erros.fromApproval(result).contains('processo de aprovação'),
      'Mapped: ' + LOBA_PR_Erros.fromApproval(result)
    );
    Assert.isNull(LOBA_PR_Erros.fromApproval(null), 'Null');
  }

  @IsTest
  static void shouldMapARealQueryOnAFieldThatIsNotThere() {
    try {
      Database.query(
        'SELECT Id, Campo_Que_Nao_Existe__c FROM Account',
        AccessLevel.USER_MODE
      );
      Assert.fail('The query must fail');
    } catch (QueryException e) {
      String message = LOBA_PR_Erros.fromException(e);
      Assert.areEqual(
        'Não tens acesso ao campo Campo_Que_Nao_Existe__c, ou ele não existe.',
        message,
        'Real query exception'
      );
    }
  }
}
