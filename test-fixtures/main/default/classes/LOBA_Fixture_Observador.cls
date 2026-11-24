/**
 * Test fixture, never packaged. Runs an approval or a DML the way the product will and reports, as plain text, exactly what
 * the platform answered: success flag, status codes, exception types and messages. Anonymous Apex has no methods, so
 * the observations call these (docs/produto/propostas-escrita.md, «Mechanisms proven»). It runs as the calling user.
 */
public with sharing class LOBA_Fixture_Observador {
  public static final String MODE_PLAIN = 'plain';
  public static final String MODE_USER = 'user';
  public static final String MODE_DATABASE_USER = 'database';
  public static final String MODE_DATABASE_SYSTEM = 'dbsystem';

  /**
   * Submits a record for approval.
   * @param recordId The record to submit.
   * @param nextApprover The approver chosen by the submitter (the fixture process asks for one), or null.
   * @param comment The submit comment.
   * @param allOrNone True to call Approval.process(request), false for Approval.process(request, false).
   * @return What came back, as text.
   */
  public static String submit(
    Id recordId,
    Id nextApprover,
    String comment,
    Boolean allOrNone
  ) {
    Approval.ProcessSubmitRequest request = new Approval.ProcessSubmitRequest();
    request.setObjectId(recordId);
    request.setComments(comment);
    if (nextApprover != null) {
      request.setNextApproverIds(new List<Id>{ nextApprover });
    }
    return run(request, allOrNone);
  }

  /**
   * Approves, rejects or recalls ('Removed') one work item.
   * @param workItemId The ProcessInstanceWorkitem (or, for a recall, the ProcessInstanceWorkitem too).
   * @param action Approve, Reject or Removed.
   * @param comment The decision comment.
   * @param allOrNone True to call Approval.process(request), false for Approval.process(request, false).
   * @return What came back, as text.
   */
  public static String decide(
    Id workItemId,
    String action,
    String comment,
    Boolean allOrNone
  ) {
    Approval.ProcessWorkitemRequest request = new Approval.ProcessWorkitemRequest();
    request.setWorkitemId(workItemId);
    request.setAction(action);
    request.setComments(comment);
    return run(request, allOrNone);
  }

  /**
   * The open work item of a record, as the current user sees it.
   * @param recordId The record in approval.
   * @return The work item Id, or null.
   */
  public static Id workItem(Id recordId) {
    List<ProcessInstanceWorkitem> items = [
      SELECT Id
      FROM ProcessInstanceWorkitem
      WHERE
        ProcessInstance.TargetObjectId = :recordId
        AND ProcessInstance.Status = 'Pending'
      LIMIT 1
    ];
    return items.isEmpty() ? null : items[0].Id;
  }

  /**
   * Updates a Quote in the given mode and reports what the platform answered.
   * @param quote The Quote with its new values.
   * @param mode plain, user (update as user) or database (Database.update(record, false, AccessLevel.USER_MODE)).
   * @return What came back, as text.
   */
  public static String updateQuote(Quote quote, String mode) {
    try {
      if (mode == MODE_PLAIN) {
        update quote;
        return 'OK (update)';
      }
      if (mode == MODE_USER) {
        update as user quote;
        return 'OK (update as user)';
      }
      if (mode == MODE_DATABASE_SYSTEM) {
        Database.SaveResult sys = Database.update(quote, false);
        return sys.isSuccess()
          ? 'OK (Database.update system mode)'
          : 'RESULT ' + describe(sys.getErrors());
      }
      Database.SaveResult result = Database.update(
        quote,
        false,
        AccessLevel.USER_MODE
      );
      return result.isSuccess()
        ? 'OK (Database.update user mode)'
        : 'RESULT ' + describe(result.getErrors());
    } catch (Exception e) {
      return 'EXCEPTION ' + describe(e);
    }
  }

  /**
   * Writes the field only a permission set grants (LOBA_Fixture_Bloqueado__c), compiled in the class so the field
   * resolves whoever runs it, and reports what the platform answered to the user.
   * @param quoteId The Quote to update, or null to insert a new one on the given opportunity.
   * @param opportunityId The opportunity for an insert.
   * @param mode plain, user, database or dbsystem.
   * @return What came back, as text.
   */
  public static String writeBlocked(Id quoteId, Id opportunityId, String mode) {
    Quote q = quoteId != null
      ? new Quote(Id = quoteId, LOBA_Fixture_Bloqueado__c = 'x-' + mode)
      : new Quote(
          Name = 'LOBA_FIXTURE_NORMAL',
          OpportunityId = opportunityId,
          LOBA_Fixture_Bloqueado__c = 'z-' + mode
        );
    try {
      if (quoteId != null) {
        return updateQuote(q, mode);
      }
      if (mode == MODE_PLAIN) {
        insert q;
        return 'OK (insert)';
      }
      if (mode == MODE_USER) {
        insert as user q;
        return 'OK (insert as user)';
      }
      Database.SaveResult r = mode == MODE_DATABASE_SYSTEM
        ? Database.insert(q, false)
        : Database.insert(q, false, AccessLevel.USER_MODE);
      return r.isSuccess()
        ? 'OK (Database.insert ' + mode + ')'
        : 'RESULT ' + describe(r.getErrors());
    } catch (Exception e) {
      return 'EXCEPTION ' + describe(e);
    }
  }

  /**
   * Reads the field only a permission set grants, in user mode and in system mode.
   * @param quoteId The Quote.
   * @return What came back, as text.
   */
  public static String readBlocked(Id quoteId) {
    String text = '';
    try {
      Quote a = [
        SELECT Id, LOBA_Fixture_Bloqueado__c
        FROM Quote
        WHERE Id = :quoteId
        WITH USER_MODE
      ];
      text += 'WITH USER_MODE: OK value=' + a.LOBA_Fixture_Bloqueado__c;
    } catch (Exception e) {
      text += 'WITH USER_MODE: ' + describe(e);
    }
    try {
      Quote b = [
        SELECT Id, LOBA_Fixture_Bloqueado__c
        FROM Quote
        WHERE Id = :quoteId
      ];
      text += ' || system: OK value=' + b.LOBA_Fixture_Bloqueado__c;
    } catch (Exception e) {
      text += ' || system: ' + describe(e);
    }
    return text;
  }

  /**
   * Describes an exception completely: type, message, and for a DmlException every row's code, message, fields and type.
   * @param e The exception.
   * @return One line of text.
   */
  public static String describe(Exception e) {
    String text = e.getTypeName() + ' | getMessage=[' + e.getMessage() + ']';
    if (e instanceof DmlException) {
      DmlException d = (DmlException) e;
      for (Integer i = 0; i < d.getNumDml(); i++) {
        text +=
          ' | dml[' +
          i +
          '] statusCode=' +
          d.getDmlStatusCode(i) +
          ' type=' +
          d.getDmlType(i) +
          ' message=[' +
          d.getDmlMessage(i) +
          '] fields=' +
          d.getDmlFieldNames(i);
      }
    }
    return text;
  }

  /**
   * Describes the errors of a Database result.
   * @param errors The errors.
   * @return One line of text.
   */
  public static String describe(List<Database.Error> errors) {
    List<String> parts = new List<String>();
    for (Database.Error er : errors) {
      parts.add(
        'statusCode=' +
          er.getStatusCode() +
          ' message=[' +
          er.getMessage() +
          '] fields=' +
          er.getFields()
      );
    }
    return String.join(parts, ' || ');
  }

  private static String run(
    Approval.ProcessRequest request,
    Boolean allOrNone
  ) {
    try {
      Approval.ProcessResult result = allOrNone
        ? Approval.process(request)
        : Approval.process(request, false);
      String text =
        'isSuccess=' +
        result.isSuccess() +
        ' instanceStatus=' +
        result.getInstanceStatus() +
        ' newWorkitems=' +
        result.getNewWorkitemIds();
      if (result.getErrors() != null && !result.getErrors().isEmpty()) {
        text += ' errors: ' + describe(result.getErrors());
      }
      return text;
    } catch (Exception e) {
      return 'EXCEPTION ' + describe(e);
    }
  }
}
