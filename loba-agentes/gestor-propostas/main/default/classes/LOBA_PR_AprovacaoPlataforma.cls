/**
 * The one place that talks to Salesforce's approval engine: submits a record, acts on a work item (approve, reject,
 * take back) and reads the pending work items of a record and of a user. Everything else in the product asks this class,
 * so the rest can be tested in an org that has no approval process.
 *
 * It never names an approval process (the platform picks the org's own), never writes a status by hand, and never
 * throws: what the platform answers, success or refusal, comes back as a Resultado with the platform's own status code
 * and text, which LOBA_PR_Erros and the actions turn into sentences. Observed on the platform (docs/produto/
 * propostas-escrita.md, «Mechanisms proven»): on success getErrors() is null, not empty; a refusal arrives as an error
 * list when the call is not all-or-none, and as a DmlException when it is.
 *
 * Reads run in user mode and say whether each work item is assigned to the running user (the actor is the user, or a
 * queue or group he belongs to). A test replaces every call with a double through the TestVisible field `duplo`.
 */
public with sharing class LOBA_PR_AprovacaoPlataforma {
  /** The action that approves a work item. */
  public static final String APROVAR = 'Approve';
  /** The action that rejects a work item. */
  public static final String REJEITAR = 'Reject';
  /** The action that takes a submission back. */
  public static final String RETIRAR = 'Removed';

  private static final Integer MAX_ROWS = 200;

  /** What the platform answered to a call. */
  public class Resultado {
    /** True when the platform accepted the call. */
    public Boolean sucesso = false;
    /** The platform's status code of the first error, e.g. NO_APPLICABLE_PROCESS; null on success. */
    public String codigo;
    /** The platform's text of the first error; null on success. */
    public String mensagem;
    /** The approval's status afterwards (Pending, Approved, Rejected, Removed); null on a refusal. */
    public String estado;
    /** The work items the call created (for example the next step); empty when none. */
    public List<Id> novosItens = new List<Id>();
  }

  /** One pending work item: a decision somebody is asked to take. */
  public class Item {
    /** The ProcessInstanceWorkitem. */
    public Id id;
    /** The record in approval. */
    public Id alvoId;
    /** Who is asked to decide: a user, a queue or a group. */
    public Id atorId;
    /** The actor's name. */
    public String atorNome;
    /** The person who sent the record for approval. */
    public Id enviadoPorId;
    /** The sender's name. */
    public String enviadoPorNome;
    /** When the work item was created. */
    public Datetime criado;
    /** The name of the approval step; null when it could not be read. */
    public String passo;
    /** True when the running user is the actor, or belongs to the queue or group that is. */
    public Boolean paraMim = false;
  }

  /** The calls a test replaces. */
  public interface Duplo {
    /** See {@link LOBA_PR_AprovacaoPlataforma#submeter}. */
    Resultado submeter(Id registo, String comentario, List<Id> aprovadores);
    /** See {@link LOBA_PR_AprovacaoPlataforma#agir}. */
    Resultado agir(Id item, String acao, String comentario);
    /** See {@link LOBA_PR_AprovacaoPlataforma#itensDe}. */
    List<Item> itensDe(Set<Id> registos);
    /** See {@link LOBA_PR_AprovacaoPlataforma#itensDoUtilizador}. */
    List<Item> itensDoUtilizador();
  }

  /** A test sets it to take the place of the platform; null in production. */
  @TestVisible
  private static Duplo duplo;

  private LOBA_PR_AprovacaoPlataforma() {
    // Static methods only.
  }

  /**
   * Submits a record for approval as the running user. The platform chooses the approval process.
   * @param registo The record to submit
   * @param comentario The comment for the approval history; may be blank
   * @param aprovadores The next approvers, for a process that asks the submitter; may be null
   * @return What the platform answered; never throws
   */
  public static Resultado submeter(
    Id registo,
    String comentario,
    List<Id> aprovadores
  ) {
    if (duplo != null) {
      return duplo.submeter(registo, comentario, aprovadores);
    }
    Approval.ProcessSubmitRequest request = new Approval.ProcessSubmitRequest();
    request.setObjectId(registo);
    request.setComments(comentario);
    if (aprovadores != null && !aprovadores.isEmpty()) {
      request.setNextApproverIds(aprovadores);
    }
    return call(request);
  }

  /**
   * Acts on a pending work item as the running user.
   * @param item The ProcessInstanceWorkitem
   * @param acao APROVAR, REJEITAR or RETIRAR
   * @param comentario The comment for the approval history; may be blank
   * @return What the platform answered; never throws
   */
  public static Resultado agir(Id item, String acao, String comentario) {
    if (duplo != null) {
      return duplo.agir(item, acao, comentario);
    }
    Approval.ProcessWorkitemRequest request = new Approval.ProcessWorkitemRequest();
    request.setWorkitemId(item);
    request.setAction(acao);
    request.setComments(comentario);
    return call(request);
  }

  /**
   * The pending work items of records, oldest first, read in user mode.
   * @param registos The records in approval (proposals)
   * @return The items; empty when none is pending or the user cannot read them
   */
  public static List<Item> itensDe(Set<Id> registos) {
    if (duplo != null) {
      return duplo.itensDe(registos);
    }
    if (registos == null || registos.isEmpty()) {
      return new List<Item>();
    }
    try {
      return toItems(
        [
          SELECT
            Id,
            TargetObjectId,
            SubmittedById,
            SubmittedBy.Name,
            (SELECT Id, ActorId, Actor.Name, CreatedDate FROM Workitems),
            (
              SELECT Id, ActorId, ProcessNode.Name, IsPending
              FROM StepsAndWorkitems
            )
          FROM ProcessInstance
          WHERE TargetObjectId IN :registos AND Status = 'Pending'
          WITH USER_MODE
          ORDER BY CreatedDate
          LIMIT :MAX_ROWS
        ],
        null
      );
    } catch (Exception e) {
      return new List<Item>();
    }
  }

  /**
   * The pending work items of proposals that wait for the running user, oldest first: those whose actor is him or a
   * queue or group he belongs to. An administrator who is not the actor does not see an item here.
   * @return The items; empty when none or when the user cannot read them
   */
  public static List<Item> itensDoUtilizador() {
    if (duplo != null) {
      return duplo.itensDoUtilizador();
    }
    try {
      Set<Id> actors = new Set<Id>{ UserInfo.getUserId() };
      for (GroupMember member : [
        SELECT GroupId
        FROM GroupMember
        WHERE UserOrGroupId = :UserInfo.getUserId()
        WITH USER_MODE
        LIMIT :MAX_ROWS
      ]) {
        actors.add(member.GroupId);
      }
      return mineOfQuotes(
        toItems(
          [
            SELECT
              Id,
              TargetObjectId,
              SubmittedById,
              SubmittedBy.Name,
              (SELECT Id, ActorId, Actor.Name, CreatedDate FROM Workitems),
              (
                SELECT Id, ActorId, ProcessNode.Name, IsPending
                FROM StepsAndWorkitems
              )
            FROM ProcessInstance
            WHERE
              Status = 'Pending'
              AND Id IN (
                SELECT ProcessInstanceId
                FROM ProcessInstanceWorkitem
                WHERE ActorId IN :actors
              )
            WITH USER_MODE
            ORDER BY CreatedDate
            LIMIT :MAX_ROWS
          ],
          actors
        )
      );
    } catch (Exception e) {
      return new List<Item>();
    }
  }

  /** The items that wait for the running user and are about a proposal. */
  @TestVisible
  private static List<Item> mineOfQuotes(List<Item> items) {
    List<Item> mine = new List<Item>();
    for (Item item : items) {
      if (item.paraMim && item.alvoId?.getSObjectType() == Quote.SObjectType) {
        mine.add(item);
      }
    }
    return mine;
  }

  // ─── The platform ────────────────────────────────────────────────────

  /** Calls the platform without all-or-none and turns whatever happens into a result. */
  private static Resultado call(Approval.ProcessRequest request) {
    try {
      Approval.ProcessResult answer = Approval.process(request, false);
      if (answer.isSuccess()) {
        return answered(
          true,
          answer.getInstanceStatus(),
          answer.getNewWorkitemIds(),
          null,
          null
        );
      }
      // getErrors() is null on success; on a refusal read it with care all the same.
      List<Database.Error> errors = answer.getErrors();
      Boolean hasError = errors != null && !errors.isEmpty();
      return answered(
        false,
        null,
        null,
        hasError ? String.valueOf(errors[0].getStatusCode()) : null,
        hasError ? errors[0].getMessage() : null
      );
    } catch (Exception e) {
      return fromException(e);
    }
  }

  /** The result of an answer given as its parts. */
  @TestVisible
  private static Resultado answered(
    Boolean success,
    String status,
    List<Id> newItems,
    String code,
    String message
  ) {
    Resultado result = new Resultado();
    result.sucesso = success;
    result.estado = status;
    result.codigo = code;
    result.mensagem = message;
    if (newItems != null) {
      result.novosItens = newItems;
    }
    return result;
  }

  /** An exception from the platform as a result: a DmlException gives its first row's status code and text. */
  @TestVisible
  private static Resultado fromException(Exception e) {
    if (e instanceof DmlException && ((DmlException) e).getNumDml() > 0) {
      DmlException failure = (DmlException) e;
      return answered(
        false,
        null,
        null,
        failure.getDmlStatusCode(0),
        failure.getDmlMessage(0)
      );
    }
    return answered(false, null, null, e.getTypeName(), e.getMessage());
  }

  // ─── Reading ─────────────────────────────────────────────────────────

  /**
   * The pending work items of some processes. A user's own queues and groups are looked up once when no actor set is
   * given.
   * @param instances The approval processes read with their work items and steps
   * @param actors The Ids that count as the running user (him, his queues and groups); null to look them up
   * @return The items, oldest first
   */
  @TestVisible
  private static List<Item> toItems(
    List<ProcessInstance> instances,
    Set<Id> actors
  ) {
    Set<Id> mine = actors ?? mineFor(instances);
    List<Item> items = new List<Item>();
    for (ProcessInstance instance : instances) {
      for (ProcessInstanceWorkitem row : instance.Workitems) {
        Item item = new Item();
        item.id = row.Id;
        item.alvoId = instance.TargetObjectId;
        item.atorId = row.ActorId;
        item.atorNome = row.Actor?.Name;
        item.enviadoPorId = instance.SubmittedById;
        item.enviadoPorNome = instance.SubmittedBy?.Name;
        item.criado = row.CreatedDate;
        item.passo = stepOf(instance, row);
        item.paraMim = mine.contains(row.ActorId);
        items.add(item);
      }
    }
    sortOldestFirst(items);
    return items;
  }

  /**
   * Puts work items in the order they were created, oldest first.
   * @param items The items; sorted in place
   */
  public static void sortOldestFirst(List<Item> items) {
    items.sort(new ByAge());
  }

  /** The Ids that count as the running user for the actors of these processes: him, and the groups he belongs to. */
  private static Set<Id> mineFor(List<ProcessInstance> instances) {
    Set<Id> mine = new Set<Id>{ UserInfo.getUserId() };
    Set<Id> groups = new Set<Id>();
    for (ProcessInstance instance : instances) {
      for (ProcessInstanceWorkitem row : instance.Workitems) {
        if (
          row.ActorId != null &&
          row.ActorId.getSObjectType() == Group.SObjectType
        ) {
          groups.add(row.ActorId);
        }
      }
    }
    if (!groups.isEmpty()) {
      // A failure here is caught by the caller, which reads nothing rather than guess who the user is.
      for (GroupMember member : [
        SELECT GroupId
        FROM GroupMember
        WHERE GroupId IN :groups AND UserOrGroupId = :UserInfo.getUserId()
        WITH USER_MODE
      ]) {
        mine.add(member.GroupId);
      }
    }
    return mine;
  }

  /** The step's name: the pending history row of the same work item, else of the same actor. */
  private static String stepOf(
    ProcessInstance instance,
    ProcessInstanceWorkitem item
  ) {
    String byActor;
    for (ProcessInstanceHistory step : instance.StepsAndWorkitems) {
      if (step.IsPending != true) {
        continue;
      }
      if (step.Id == item.Id) {
        return step.ProcessNode?.Name;
      }
      if (byActor == null && step.ActorId == item.ActorId) {
        byActor = step.ProcessNode?.Name;
      }
    }
    return byActor;
  }

  /** Oldest first. */
  private class ByAge implements System.Comparator<Item> {
    public Integer compare(Item left, Item right) {
      if (left.criado == right.criado) {
        return 0;
      }
      return left.criado == null ||
        (right.criado != null &&
        left.criado < right.criado)
        ? -1
        : 1;
    }
  }
}
